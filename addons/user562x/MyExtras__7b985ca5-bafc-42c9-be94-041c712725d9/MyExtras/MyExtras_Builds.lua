local ME = MyExtras
local Builds = {}
ME.Builds = Builds

--------------------------------------------------
-- Config
--------------------------------------------------
local SUBMENU_ICON   = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_skills.dds"
local CHAT_TAG       = "Builds"
local EVENT_NAME     = ME.name .. "_Builds"
local STEP_MS        = 600
local START_WAIT_MS  = 6000
local RESULT_WAIT_MS = 8000
local GEAR_STEP_MS   = 400
local SESSION_MS     = 300
local SCREEN_MS      = 420
local PAUSE_POLL_MS  = 500
local PAUSE_LIMIT_MS = 60000
local MAX_CAST_RETRIES = 3
local RETRY_MS       = 1000
local ATTR_WAIT_S    = 10
local GIVE_UP_MS     = 30000
local CLEAN_NAME     = "Clean"
local RADIAL_ID      = "myextrasbuilds"
local RADIAL_NAME    = "MyExtras Builds"
local RADIAL_ICON    = "EsoUI/Art/Armory/buildItem_icon.dds"
local NAME_COLOR     = "FFFFFF"
local EMPTY_COLOR    = "8C8C8C"

local BAR_CATEGORIES = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
local BAR_NAMES      = {
    [HOTBAR_CATEGORY_PRIMARY] = "Front Bar",
    [HOTBAR_CATEGORY_BACKUP]  = "Back Bar",
}
local ATTRIBUTES     = { ATTRIBUTE_HEALTH, ATTRIBUTE_MAGICKA, ATTRIBUTE_STAMINA }
local ATTRIBUTE_NAMES = {
    [ATTRIBUTE_HEALTH]  = "Health",
    [ATTRIBUTE_MAGICKA] = "Magicka",
    [ATTRIBUTE_STAMINA] = "Stamina",
}

Builds.charDefaults = {
    buildsEnabled  = false,
}

local loading = nil

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function CV()
    return ME.charVariables
end

local function IsOn()
    local cv = CV()
    return cv ~= nil and cv.buildsEnabled == true
end

local function Say(text)
    ME:Chat(ME:ChatPrefix(CHAT_TAG) .. text)
end

local function BracketLink(link)
    return (link:gsub("^|H0:", "|H1:", 1))
end

local function Plural(count, word)
    if count == 1 then return "1 " .. word end
    return count .. " " .. word .. "s"
end

local function List()
    local cv = CV()
    if not cv then return {} end
    if type(cv.builds) ~= "table" then cv.builds = {} end
    return cv.builds
end

local function Trim(text)
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function FindByName(name)
    local lower = Trim(name):lower()
    local builds = List()
    for i = 1, #builds do
        if builds[i].name:lower() == lower then return builds[i], i end
    end
    return nil
end

local function IndexOf(build)
    local builds = List()
    for i = 1, #builds do
        if builds[i] == build then return i end
    end
    return nil
end

local function SkillName(abilityId)
    if not abilityId or abilityId == 0 then return nil end
    local name = GetAbilityName(abilityId)
    if not name or name == "" then return nil end
    return ZO_CachedStrFormat("<<C:1>>", name)
end

local function LineName(lineData)
    if not lineData then return "?" end
    return ZO_CachedStrFormat("<<C:1>>", lineData:GetName())
end

local function MundusName(stone)
    return ZO_CachedStrFormat("<<C:1>>", GetString("SI_MUNDUSSTONE", stone))
end

local function RadialLib()
    local lib = rawget(_G, "LibRadialMenu")
    if type(lib) == "table" and type(lib.RegisterAddon) == "function" and type(lib.RegisterEntry) == "function" then
        return lib
    end
    return nil
end

local function BuildKey(build)
    if type(build.key) ~= "string" or build.key == "" then
        build.key = string.format("%x%04x", GetTimeStamp(), math.random(0, 65535))
    end
    return build.key
end

local function FindByKey(key)
    local builds = List()
    for i = 1, #builds do
        if builds[i].key == key then return builds[i] end
    end
    return nil
end

local radialAdded = false

function Builds:SyncRadial()
    local lib = RadialLib()
    if not lib then return end
    if not radialAdded then
        lib:RegisterAddon(RADIAL_ID, RADIAL_NAME)
        radialAdded = true
    end
    local entries = type(lib.registeredEntries) == "table" and lib.registeredEntries[RADIAL_ID]
    if type(entries) == "table" then
        for key in pairs(entries) do entries[key] = nil end
    end
    if not IsOn() then return end
    lib:RegisterEntry(RADIAL_ID, CLEAN_NAME, "clean", RADIAL_ICON,
        function() Builds:Load(Builds.clean) end,
        "Loads your " .. CLEAN_NAME .. " build.")
    local builds = List()
    for i = 1, #builds do
        local build = builds[i]
        local key = BuildKey(build)
        lib:RegisterEntry(RADIAL_ID, build.name, key, RADIAL_ICON,
            function()
                local current = FindByKey(key)
                if current then
                    Builds:Load(current)
                else
                    Say("That build isn't on this character.")
                end
            end,
            "Loads your " .. build.name .. " build.")
    end
end

local function RefreshPanel()
    local panel = ME.settingsPanel
    if panel and panel.RefreshPages then panel:RefreshPages() end
    Builds:SyncRadial()
end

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

local function IsCrafted(skillData)
    return skillData.IsCraftedAbility ~= nil and skillData:IsCraftedAbility() == true
end

local function EachSkill(callback)
    for _, typeData in SKILLS_DATA_MANAGER:SkillTypeIterator() do
        for _, lineData in typeData:SkillLineIterator() do
            for _, skillData in lineData:SkillIterator() do
                callback(skillData, lineData)
            end
        end
    end
end

local function FindSkill(entry)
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

local function ReadSkills()
    local skills = {}
    EachSkill(function(skillData)
        if IsCrafted(skillData) or not skillData:IsPurchased() then return end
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

local function ClassLines()
    local lines = {}
    local typeData = SKILLS_DATA_MANAGER:GetSkillTypeData(SKILL_TYPE_CLASS)
    if not typeData then return lines end
    for _, lineData in typeData:SkillLineIterator() do
        local isMastery = lineData.IsClassMastery and lineData:IsClassMastery()
        if not isMastery and lineData:IsActive() then lines[#lines + 1] = lineData:GetId() end
    end
    return lines
end

local function SlotRange()
    if GetAssignableAbilityBarStartAndEndSlots then
        local first, last = GetAssignableAbilityBarStartAndEndSlots()
        if first and last then return first, last end
    end
    return ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1, ACTION_BAR_ULTIMATE_SLOT_INDEX + 1
end

local function ReadBars()
    local bars = {}
    local first, last = SlotRange()
    for _, category in ipairs(BAR_CATEGORIES) do
        local hotbar = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(category)
        local bar = {}
        if hotbar then
            for slot = first, last do
                local slotData = hotbar:GetSlotData(slot)
                local skillData = slotData and slotData.GetPlayerSkillData and slotData:GetPlayerSkillData()
                if skillData then
                    local entry = SkillEntry(skillData)
                    if IsCrafted(skillData) then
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
    for _, attribute in ipairs(ATTRIBUTES) do
        points[attribute] = GetAttributeSpentPoints(attribute) or 0
    end
    return points
end

local function MundusBuffs()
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

local function ReadMundus()
    local stones = {}
    local buffs = MundusBuffs()
    for i = 1, #buffs do
        if buffs[i].stone ~= MUNDUS_STONE_INVALID then stones[#stones + 1] = buffs[i].stone end
    end
    return stones
end

--------------------------------------------------
-- Gear, Quickslots and Champion Points
--------------------------------------------------
local WEAPON_SLOTS  = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_POISON,
                        EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF, EQUIP_SLOT_BACKUP_POISON }
local ARMOR_SLOTS   = { EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND,
                        EQUIP_SLOT_WAIST, EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET }
local JEWELRY_SLOTS = { EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2 }
local QUICKSLOT_ORDER = { 4, 3, 2, 1, 8, 7, 6, 5 }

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
    Add(WEAPON_SLOTS)
    Add(ARMOR_SLOTS)
    Add(JEWELRY_SLOTS)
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
local function Snapshot(name)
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
        skills     = ReadSkills(),
        lines      = ClassLines(),
        bars       = ReadBars(),
        attributes = ReadAttributes(),
        mundus     = ReadMundus(),
        gear       = ReadGear(),
        quickslots = ReadQuickslots(),
        champion   = ReadChampion(),
        stats      = stats,
        effects    = effects,
    }
end

local function CleanBuild()
    local attributes = {}
    for _, attribute in ipairs(ATTRIBUTES) do attributes[attribute] = 0 end
    return {
        name       = CLEAN_NAME,
        clean      = true,
        skills     = {},
        bars       = { [HOTBAR_CATEGORY_PRIMARY] = {}, [HOTBAR_CATEGORY_BACKUP] = {} },
        attributes = attributes,
        mundus     = {},
        gear       = {},
        quickslots = {},
        champion   = { stars = {}, spent = {}, points = {} },
    }
end

--------------------------------------------------
-- Planning
--------------------------------------------------
local function TargetMap(build)
    local targets = {}
    local missing = 0
    for _, entry in ipairs(build.skills or {}) do
        local skillData = FindSkill(entry)
        if skillData and not IsCrafted(skillData) then
            targets[skillData] = entry
        else
            missing = missing + 1
        end
    end
    return targets, missing
end

local function LinesDiffer(build)
    if build.clean or type(build.lines) ~= "table" or #build.lines == 0 then return false end
    local current = {}
    for _, id in ipairs(ClassLines()) do current[id] = true end
    for _, id in ipairs(build.lines) do
        if not current[id] then return true end
    end
    return false
end

local function NeedsSkillRespec(build, targets)
    if LinesDiffer(build) then return true end
    local needed = false
    EachSkill(function(skillData)
        if needed or IsCrafted(skillData) or not skillData:IsPurchased() then return end
        local entry = targets[skillData]
        if skillData:IsPassive() then
            local rank = skillData:GetCurrentRank() or 1
            local floor = skillData:IsAutoGrant() and 1 or 0
            local want = entry and (entry.r or 1) or floor
            if rank > want then needed = true end
        else
            local morph = skillData:GetCurrentMorphSlot()
            if not entry then
                if not skillData:IsAutoGrant() or morph ~= MORPH_SLOT_BASE then needed = true end
            elseif morph ~= MORPH_SLOT_BASE and entry.m ~= morph then
                needed = true
            end
        end
    end)
    return needed
end

local function SkillsMatch(targets)
    local match = true
    for skillData, entry in pairs(targets) do
        if not skillData:IsPurchased() then
            match = false
        elseif skillData:IsPassive() then
            if (skillData:GetCurrentRank() or 1) < (entry.r or 1) then match = false end
        elseif (entry.m or MORPH_SLOT_BASE) ~= skillData:GetCurrentMorphSlot() then
            match = false
        end
    end
    return match
end

local function NeedsAttributeRespec(build)
    local total, lower = 0, false
    for _, attribute in ipairs(ATTRIBUTES) do
        local want = build.attributes and build.attributes[attribute] or 0
        local have = GetAttributeSpentPoints(attribute) or 0
        if want < have then lower = true end
        total = total + want - have
    end
    return lower, total
end

local function AttributesMatch(build)
    for _, attribute in ipairs(ATTRIBUTES) do
        local want = build.attributes and build.attributes[attribute] or 0
        if (GetAttributeSpentPoints(attribute) or 0) ~= want then return false end
    end
    return true
end

--------------------------------------------------
-- Applying
--------------------------------------------------
local function BuySkills(targets, report)
    local batch = SKILLS_AND_ACTION_BAR_MANAGER:DoesSkillPointAllocationModeBatchSave()
    local failed = 0
    for skillData, entry in pairs(targets) do
        local allocator = skillData:GetPointAllocator()
        local ok = true
        if allocator then
            if not allocator:IsPurchased() then
                ok = allocator:Purchase() == true
            end
            if ok and skillData:IsPassive() then
                local want = entry.r or 1
                local guard = 0
                while allocator:GetSkillProgressionKey() < want and guard < 10 do
                    guard = guard + 1
                    if not allocator:IncreaseRank() then ok = false break end
                end
            elseif ok and entry.m and entry.m ~= MORPH_SLOT_BASE and allocator:GetSkillProgressionKey() ~= entry.m then
                if batch or allocator:GetSkillProgressionKey() == MORPH_SLOT_BASE then
                    ok = allocator:Morph(entry.m) == true
                else
                    ok = false
                end
            end
        else
            ok = false
        end
        if not ok then failed = failed + 1 end
    end
    if report then report.skillsFailed = failed end
    return failed
end

local function SetBars(build, report)
    local first, last = SlotRange()
    local failed = 0
    for _, category in ipairs(BAR_CATEGORIES) do
        local hotbar = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(category)
        local bar = build.bars and build.bars[category] or {}
        if hotbar then
            for slot = first, last do
                local entry = bar[slot]
                local skillData = entry and FindSkill(entry)
                if skillData then
                    local current = hotbar:GetSlotData(slot)
                    local same = current and current.EqualsSkillData and current:EqualsSkillData(skillData)
                    if not same then
                        if hotbar:GetExpectedSkillSlotResult(slot, skillData) == HOT_BAR_RESULT_SUCCESS then
                            hotbar:AssignSkillToSlot(slot, skillData)
                        else
                            failed = failed + 1
                        end
                    end
                elseif entry then
                    failed = failed + 1
                else
                    local current = hotbar:GetSlotData(slot)
                    local empty = not (current and current.GetPlayerSkillData and current:GetPlayerSkillData())
                    if not empty and hotbar:GetExpectedSlotEditResult(slot) == HOT_BAR_RESULT_SUCCESS then
                        hotbar:ClearSlot(slot)
                    end
                end
            end
        end
    end
    if report then report.barsFailed = failed end
    return failed
end

local function SwapLines(build, report)
    if build.clean or type(build.lines) ~= "table" or #build.lines == 0 then return end
    if not SKILLS_AND_ACTION_BAR_MANAGER:DoesSkillPointAllocationModeAllowSkillLineRespec() then return end
    local manager = SKILL_LINE_ASSIGNMENT_MANAGER
    if not manager then return end
    manager:Reset()

    local wanted = {}
    for _, id in ipairs(build.lines) do wanted[id] = true end
    local current = {}
    for _, id in ipairs(ClassLines()) do current[id] = true end

    local toAdd, toRemove = {}, {}
    for id in pairs(wanted) do
        if not current[id] then
            local lineData = SKILLS_DATA_MANAGER:GetSkillLineDataById(id)
            if lineData and lineData.CanActivateForRespec and lineData:CanActivateForRespec() then
                toAdd[#toAdd + 1] = lineData
            elseif lineData then
                report.linesFailed[#report.linesFailed + 1] = LineName(lineData)
            end
        end
    end
    for id in pairs(current) do
        if not wanted[id] then
            local lineData = SKILLS_DATA_MANAGER:GetSkillLineDataById(id)
            if lineData then toRemove[#toRemove + 1] = lineData end
        end
    end

    local swaps = zo_min(#toAdd, #toRemove)
    for i = 1, swaps do
        manager:DeactivateSkillLine(toRemove[i])
        manager:ActivateSkillLine(toAdd[i])
    end
    for i = swaps + 1, #toAdd do
        report.linesFailed[#report.linesFailed + 1] = LineName(toAdd[i])
    end
end

--------------------------------------------------
-- Steps
--------------------------------------------------
local function ClearWaits()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "SkillStart", EVENT_START_SKILL_RESPEC)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "SkillResult", EVENT_SKILL_RESPEC_RESULT)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "AttrStart", EVENT_START_ATTRIBUTE_RESPEC)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "AttrResult", EVENT_ATTRIBUTE_RESPEC_RESULT)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "ChampionResult", EVENT_CHAMPION_PURCHASE_RESULT)
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Timeout")
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Later")
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Pause")
end

local function Later(ms, callback)
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Later")
    EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Later", ms, function()
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Later")
        callback()
    end)
end

local function Timeout(ms, callback)
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Timeout")
    EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Timeout", ms, function()
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Timeout")
        callback()
    end)
end

local function CloseMenus()
    if SCENE_MANAGER and SCENE_MANAGER.ShowBaseScene then SCENE_MANAGER:ShowBaseScene() end
end

local function EndRespec(interaction)
    if GetInteractionType and GetInteractionType() == interaction and EndInteraction then
        EndInteraction(interaction)
    end
end

local function ShowScreen(gamepadScene, keyboardScene)
    local name = IsInGamepadPreferredMode() and gamepadScene or keyboardScene
    if SCENE_MANAGER:IsShowing(name) then return end
    SCENE_MANAGER:Show(name)
end

local function CloseSessions()
    EndRespec(INTERACTION_SKILL_RESPEC)
    EndRespec(INTERACTION_ATTRIBUTE_RESPEC)
    CloseMenus()
end

local RunAttributes
local RunChampion

local function Finish()
    ClearWaits()
    local state = loading
    loading = nil
    if not state then return end
    local build, report = state.build, state.report
    CloseSessions()

    local spent = (state.goldBefore or 0) - (GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) or 0)
    local loaded = "Loaded |c" .. NAME_COLOR .. build.name .. "|r."
    if report.stopped then
        loaded = "Couldn't finish loading |c" .. NAME_COLOR .. build.name
            .. "|r because it was paused for too long. Load the build again to finish it."
    end
    if spent > 0 then loaded = loaded .. " Spent " .. ZO_CommaDelimitNumber(spent) .. " gold." end
    Say(loaded)
    if report.skillError then Say(report.skillError) end
    local skillsLost = (report.skillsFailed or 0) + (report.skillsMissing or 0) + (report.barsFailed or 0)
    if skillsLost > 0 then
        Say("Couldn't load " .. Plural(skillsLost, "skill") .. " from this build.")
    end
    if report.attributeError then Say(report.attributeError) end
    if report.championNoGold then
        Say("You need " .. ZO_CommaDelimitNumber(report.championNoGold)
            .. " gold for a champion point respec, so your champion points weren't changed.")
    elseif report.championError then
        Say("Couldn't load your champion points: " .. report.championError)
    end
    for _, link in ipairs(report.gearMissing or {}) do
        Say("Couldn't find " .. BracketLink(link) .. " in your inventory.")
    end
    if report.bagFull then
        Say("Your inventory is full, so some gear couldn't be taken off.")
    end
    if report.gearFailed and report.gearFailed > 0 then
        Say("Couldn't equip " .. Plural(report.gearFailed, "item") .. ". Try loading the build again.")
    end
    for _, item in ipairs(report.quickMissing or {}) do
        Say("Couldn't find " .. BracketLink(item) .. " for your quickslots.")
    end
    if report.quickFailed and report.quickFailed > 0 then
        Say("Couldn't set " .. Plural(report.quickFailed, "quickslot") .. ".")
    end
    if build.clean then
        if #ReadMundus() > 0 then
            Say("Your mundus stone can't be removed, so you'll need to change it yourself.")
        end
    else
        local stones = build.mundus or {}
        local have = {}
        for _, stone in ipairs(ReadMundus()) do have[stone] = true end
        for _, stone in ipairs(stones) do
            if not have[stone] then
                local name = MundusName(stone)
                Say("This build uses " .. name .. ". Visit " .. name .. " mundus stone to get it.")
            end
        end
        local warned = {}
        for _, category in ipairs(BAR_CATEGORIES) do
            for _, entry in pairs(build.bars and build.bars[category] or {}) do
                local skillData = type(entry.sc) == "table" and FindSkill(entry)
                if skillData and IsCrafted(skillData) then
                    local craftedId = skillData:GetCraftedAbilityId()
                    local a, b, c = GetCraftedAbilityActiveScriptIds(craftedId)
                    local saved = entry.sc
                    if not warned[craftedId] and ((saved[1] or 0) ~= a or (saved[2] or 0) ~= b or (saved[3] or 0) ~= c) then
                        warned[craftedId] = true
                        local name = ZO_CachedStrFormat("<<C:1>>", GetCraftedAbilityDisplayName(craftedId))
                        Say("Your " .. name .. " uses different scripts than this build. Visit a scribing altar to change them.")
                    end
                end
            end
        end
    end
end

local PLACE_NAMES = {}
for key, text in pairs({
    INTERACTION_BANK         = "at the bank",
    INTERACTION_GUILDBANK    = "at the guild bank",
    INTERACTION_CRAFT        = "at a crafting station",
    INTERACTION_STORE        = "at a merchant",
    INTERACTION_VENDOR       = "at a merchant",
    INTERACTION_TRADINGHOUSE = "at a guild trader",
    INTERACTION_STABLE       = "at the stables",
    INTERACTION_DYE_STATION  = "at a dye station",
    INTERACTION_RETRAIT      = "at a transmute station",
    INTERACTION_ARMORY       = "at the armory",
    INTERACTION_MAIL         = "in your mail",
    INTERACTION_CONVERSATION = "talking to someone",
    INTERACTION_QUEST        = "talking to someone",
}) do
    local value = rawget(_G, key)
    if value then PLACE_NAMES[value] = text end
end

local function BusyReason()
    if IsUnitInCombat("player") then return "combat" end
    if IsUnitDead("player") or (IsUnitDeadOrReincarnating and IsUnitDeadOrReincarnating("player")) then
        return "dead"
    end
    local interaction = GetInteractionType and GetInteractionType() or INTERACTION_NONE
    if interaction ~= INTERACTION_NONE and interaction ~= INTERACTION_SKILL_RESPEC
        and interaction ~= INTERACTION_ATTRIBUTE_RESPEC then
        return "interact", interaction
    end
    return nil
end

local function PauseText(reason, interaction)
    if reason == "combat" then
        return "Loading paused while you're in combat. It will continue once combat ends."
    elseif reason == "dead" then
        return "Loading paused while you're dead. It will continue once you revive."
    end
    local place = PLACE_NAMES[interaction] or "interacting with something"
    return "Loading paused while you're " .. place .. ". It will continue once you close it."
end

local function WhenFree(step)
    local state = loading
    if not state then return end
    local reason, interaction = BusyReason()
    if not reason then
        state.pausedAt, state.pauseKey = nil, nil
        step()
        return
    end
    local now = GetFrameTimeMilliseconds()
    state.pausedAt = state.pausedAt or now
    local key = reason .. tostring(interaction or "")
    if state.pauseKey ~= key then
        state.pauseKey = key
        Say(PauseText(reason, interaction))
    end
    if now - state.pausedAt >= PAUSE_LIMIT_MS then
        state.report.stopped = true
        Finish()
        return
    end
    EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Pause", PAUSE_POLL_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Pause")
        WhenFree(step)
    end)
end

local function SkillFail(text)
    local state = loading
    if not state then return end
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "SkillStart", EVENT_START_SKILL_RESPEC)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "SkillResult", EVENT_SKILL_RESPEC_RESULT)
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Timeout")
    state.report.skillError = text
    EndRespec(INTERACTION_SKILL_RESPEC)
    CloseMenus()
    Later(SESSION_MS, function() if loading then RunAttributes() end end)
end

local function AfterSkills()
    local state = loading
    if not state then return end
    BuySkills(state.targets, state.report)
    SetBars(state.build, state.report)
    Later(STEP_MS, function()
        if not loading then return end
        EndRespec(INTERACTION_SKILL_RESPEC)
        CloseMenus()
        local wait = SESSION_MS
        if loading.skillRespecDone and NeedsAttributeRespec(loading.build) then
            Say("Respeccing your attributes in " .. ATTR_WAIT_S .. " seconds.")
            wait = ATTR_WAIT_S * 1000 - STEP_MS
        end
        Later(wait, function() if loading then RunAttributes() end end)
    end)
end

local function SendSkillRespec()
    local state = loading
    if not state then return end
    if SKILLS_AND_ACTION_BAR_MANAGER:GetSkillPointAllocationMode() ~= SKILL_POINT_ALLOCATION_MODE_FULL then
        SkillFail("Couldn't respec your skills. Load the build again to finish them.")
        return
    end

    SKILL_POINT_ALLOCATION_MANAGER:ClearPointsOnAllSkillLines()
    SwapLines(state.build, state.report)
    BuySkills(state.targets)
    SetBars(state.build)

    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "SkillResult", EVENT_SKILL_RESPEC_RESULT, function(_, result)
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "SkillResult", EVENT_SKILL_RESPEC_RESULT)
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Timeout")
        if not loading then return end
        if result == RESPEC_RESULT_SUCCESS then
            loading.skillRespecDone = true
            Later(STEP_MS, AfterSkills)
        elseif result == RESPEC_RESULT_IS_IN_COMBAT
            or (result == RESPEC_RESULT_CAST_CANCELED and (loading.skillCasts or 0) < MAX_CAST_RETRIES) then
            if result == RESPEC_RESULT_CAST_CANCELED then loading.skillCasts = (loading.skillCasts or 0) + 1 end
            EndRespec(INTERACTION_SKILL_RESPEC)
            Later(RETRY_MS, function() if loading then Builds:RunSkills() end end)
        elseif result == RESPEC_RESULT_ON_COOLDOWN_SKILLS then
            local now = GetFrameTimeMilliseconds()
            loading.skillFirstTry = loading.skillFirstTry or now
            if now - loading.skillFirstTry < GIVE_UP_MS then
                EndRespec(INTERACTION_SKILL_RESPEC)
                Later(RETRY_MS, function() if loading then Builds:RunSkills() end end)
            else
                SkillFail("Couldn't respec your skills. Load the build again to finish them.")
            end
        else
            SkillFail("Couldn't load your skills: " .. GetString("SI_RESPECRESULT", result))
        end
    end)
    Timeout(RESULT_WAIT_MS, function() SkillFail("Couldn't respec your skills. Load the build again to finish them.") end)
    SKILLS_AND_ACTION_BAR_MANAGER:ApplyChanges()
end

local function RunSkillsNow()
    local state = loading
    if not state then return end
    local targets, missing = TargetMap(state.build)
    state.targets = targets
    state.report.skillsMissing = missing

    if not NeedsSkillRespec(state.build, targets) then
        if SkillsMatch(targets) then
            SetBars(state.build, state.report)
            Later(STEP_MS, function() if loading then RunAttributes() end end)
        else
            AfterSkills()
        end
        return
    end

    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "SkillStart", EVENT_START_SKILL_RESPEC, function()
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "SkillStart", EVENT_START_SKILL_RESPEC)
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Timeout")
        Later(200, SendSkillRespec)
    end)
    Timeout(START_WAIT_MS, function() SkillFail("Couldn't respec your skills. Load the build again to finish them.") end)
    if GetInteractionType and GetInteractionType() == INTERACTION_SKILL_RESPEC then
        SKILLS_AND_ACTION_BAR_MANAGER:SetSkillPointAllocationMode(SKILL_POINT_ALLOCATION_MODE_FULL)
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "SkillStart", EVENT_START_SKILL_RESPEC)
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Timeout")
        Later(200, SendSkillRespec)
    else
        ShowScreen("gamepad_skills_root", "skills")
        Later(SCREEN_MS, function() if loading then StartSkillRespecFromUI() end end)
    end
end

local function AttributeTargets(build, report)
    local available = GetAttributeUnspentPoints() or 0
    for _, attribute in ipairs(ATTRIBUTES) do
        available = available + (GetAttributeSpentPoints(attribute) or 0)
    end
    local targets = {}
    for _, attribute in ipairs(ATTRIBUTES) do
        local want = build.attributes and build.attributes[attribute] or 0
        if want > available then
            want = available
            report.attributesShort = true
        end
        available = available - want
        targets[attribute] = want
    end
    return targets
end

local function AfterAttributes()
    if not loading then return end
    EndRespec(INTERACTION_ATTRIBUTE_RESPEC)
    CloseMenus()
    Later(SESSION_MS, function() if loading then RunChampion() end end)
end

local function SendAttributeRespec()
    local state = loading
    if not state then return end
    local targets = AttributeTargets(state.build, state.report)
    local deltas = {}
    for i, attribute in ipairs(ATTRIBUTES) do
        deltas[i] = targets[attribute] - (GetAttributeSpentPoints(attribute) or 0)
    end

    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "AttrResult", EVENT_ATTRIBUTE_RESPEC_RESULT, function(_, result)
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "AttrResult", EVENT_ATTRIBUTE_RESPEC_RESULT)
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Timeout")
        if not loading then return end
        local now = GetFrameTimeMilliseconds()
        if result == RESPEC_RESULT_SUCCESS then
            Later(STEP_MS, AfterAttributes)
        elseif result == RESPEC_RESULT_IS_IN_COMBAT_ATTRIBUTE or result == RESPEC_RESULT_IS_IN_COMBAT
            or (result == RESPEC_RESULT_CAST_CANCELED and (loading.attrCasts or 0) < MAX_CAST_RETRIES) then
            if result == RESPEC_RESULT_CAST_CANCELED then loading.attrCasts = (loading.attrCasts or 0) + 1 end
            EndRespec(INTERACTION_ATTRIBUTE_RESPEC)
            Later(RETRY_MS, function() if loading then RunAttributes() end end)
        elseif result == RESPEC_RESULT_ON_COOLDOWN_ATTRIBUTES then
            loading.attrFirstTry = loading.attrFirstTry or now
            EndRespec(INTERACTION_ATTRIBUTE_RESPEC)
            if now - loading.attrFirstTry < GIVE_UP_MS then
                Later(RETRY_MS, function() if loading then RunAttributes() end end)
            else
                loading.report.attributeError = "Couldn't respec your attributes. Load the build again to finish them."
                AfterAttributes()
            end
        else
            loading.report.attributeError = "Couldn't load your attributes: " .. GetString("SI_RESPECRESULT", result)
            AfterAttributes()
        end
    end)
    Timeout(RESULT_WAIT_MS, function()
        if not loading then return end
        loading.report.attributeError = "Couldn't respec your attributes. Load the build again to finish them."
        AfterAttributes()
    end)
    SendAttributePointAllocationRequest(RESPEC_PAYMENT_TYPE_GOLD, deltas[1], deltas[2], deltas[3])
end

local function RunAttributesNow()
    local state = loading
    if not state then return end
    local build = state.build
    if AttributesMatch(build) then
        AfterAttributes()
        return
    end

    local lower = NeedsAttributeRespec(build)
    if not lower then
        local targets = AttributeTargets(build, state.report)
        local adds = {}
        for i, attribute in ipairs(ATTRIBUTES) do
            adds[i] = zo_max(0, targets[attribute] - (GetAttributeSpentPoints(attribute) or 0))
        end
        if adds[1] + adds[2] + adds[3] > 0 then PurchaseAttributes(adds[1], adds[2], adds[3]) end
        Later(STEP_MS, AfterAttributes)
        return
    end

    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "AttrStart", EVENT_START_ATTRIBUTE_RESPEC, function()
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "AttrStart", EVENT_START_ATTRIBUTE_RESPEC)
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Timeout")
        Later(200, SendAttributeRespec)
    end)
    Timeout(START_WAIT_MS, function()
        if not loading then return end
        loading.report.attributeError = "Couldn't respec your attributes. Load the build again to finish them."
        AfterAttributes()
    end)
    if GetInteractionType and GetInteractionType() == INTERACTION_ATTRIBUTE_RESPEC then
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "AttrStart", EVENT_START_ATTRIBUTE_RESPEC)
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Timeout")
        Later(200, SendAttributeRespec)
    else
        ShowScreen("gamepad_stats_root", "stats")
        Later(SCREEN_MS, function() if loading then StartAttributeRespecFromUI() end end)
    end
end

--------------------------------------------------
-- Champion Points
--------------------------------------------------
local function ChampionTarget(build)
    if not IsChampionSystemUnlocked or not IsChampionSystemUnlocked() then return nil end
    local champion = build.champion
    if type(champion) ~= "table" then return nil end
    return champion.points or {}, champion.stars or {}
end

local function EachChampionSkill(callback)
    for disciplineIndex = 1, GetNumChampionDisciplines() do
        local disciplineId = GetChampionDisciplineId(disciplineIndex)
        for skillIndex = 1, GetNumChampionDisciplineSkills(disciplineIndex) do
            local skillId = GetChampionSkillId(disciplineIndex, skillIndex)
            if skillId then callback(skillId, disciplineId) end
        end
    end
end

local function ChampionPlan(build)
    local points, stars = ChampionTarget(build)
    if not points then return false, false end
    local changed, respec = false, false
    local adding = {}
    EachChampionSkill(function(skillId, disciplineId)
        local have = GetNumPointsSpentOnChampionSkill(skillId) or 0
        local want = points[skillId] or 0
        if have > want then
            changed, respec = true, true
        elseif have < want then
            changed = true
            adding[disciplineId] = (adding[disciplineId] or 0) + want - have
        end
    end)
    for disciplineId, amount in pairs(adding) do
        if amount > (GetNumUnspentChampionPoints(disciplineId) or 0) then respec = true end
    end
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    for slot = first or 1, last or 0 do
        local have = GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION) or 0
        if have ~= (stars[slot] or 0) then changed = true end
    end
    return changed, respec
end

local RunGear

local function ChampionDone()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "ChampionResult", EVENT_CHAMPION_PURCHASE_RESULT)
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Timeout")
    Later(STEP_MS, function() if loading then RunGear() end end)
end

local function RunChampionNow()
    local state = loading
    if not state then return end
    local build, report = state.build, state.report
    local changed, respec = ChampionPlan(build)
    if not changed then
        RunGear()
        return
    end
    if respec then
        local cost = GetChampionRespecCost and GetChampionRespecCost() or 0
        local gold = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) or 0
        if gold < cost then
            report.championNoGold = cost
            RunGear()
            return
        end
    end
    local points, stars = ChampionTarget(build)

    PrepareChampionPurchaseRequest(respec)
    EachChampionSkill(function(skillId)
        local want = points[skillId] or 0
        local have = GetNumPointsSpentOnChampionSkill(skillId) or 0
        if respec or have < want then
            AddSkillToChampionPurchaseRequest(skillId, want)
        end
    end)
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    for slot = first or 1, last or 0 do
        local want = stars[slot]
        if want and want ~= 0 then
            if WouldChampionSkillNodeBeUnlocked(want, points[want] or 0) then
                AddHotbarSlotToChampionPurchaseRequest(slot, want)
            else
                AddHotbarSlotToChampionPurchaseRequest(slot, nil)
                report.starsFailed = (report.starsFailed or 0) + 1
            end
        else
            AddHotbarSlotToChampionPurchaseRequest(slot, nil)
        end
    end

    local expected = GetExpectedResultForChampionPurchaseRequest()
    if expected == CHAMPION_PURCHASE_IN_COMBAT then
        Later(RETRY_MS, function() if loading then RunChampion() end end)
        return
    end
    if expected ~= CHAMPION_PURCHASE_SUCCESS then
        report.championError = GetString("SI_CHAMPIONPURCHASERESULT", expected)
        RunGear()
        return
    end

    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "ChampionResult", EVENT_CHAMPION_PURCHASE_RESULT, function(_, result)
        if not loading then return end
        if result == CHAMPION_PURCHASE_IN_COMBAT then
            EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "ChampionResult", EVENT_CHAMPION_PURCHASE_RESULT)
            EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Timeout")
            Later(RETRY_MS, function() if loading then RunChampion() end end)
            return
        end
        if result ~= CHAMPION_PURCHASE_SUCCESS then
            report.championError = GetString("SI_CHAMPIONPURCHASERESULT", result)
        end
        ChampionDone()
    end)
    Timeout(RESULT_WAIT_MS, function()
        if not loading then return end
        report.championError = "the game didn't answer"
        ChampionDone()
    end)
    SendChampionPurchaseRequest()
end

--------------------------------------------------
-- Gear
--------------------------------------------------
local GEAR_UNEQUIP_ORDER = {}
local GEAR_EQUIP_ORDER = {}
do
    for _, list in ipairs({ ARMOR_SLOTS, JEWELRY_SLOTS }) do
        for _, slot in ipairs(list) do GEAR_EQUIP_ORDER[#GEAR_EQUIP_ORDER + 1] = slot end
    end
    for _, slot in ipairs(WEAPON_SLOTS) do GEAR_EQUIP_ORDER[#GEAR_EQUIP_ORDER + 1] = slot end
    for _, slot in ipairs(WEAPON_SLOTS) do GEAR_UNEQUIP_ORDER[#GEAR_UNEQUIP_ORDER + 1] = slot end
    for _, list in ipairs({ ARMOR_SLOTS, JEWELRY_SLOTS }) do
        for _, slot in ipairs(list) do GEAR_UNEQUIP_ORDER[#GEAR_UNEQUIP_ORDER + 1] = slot end
    end
end

local POISON_SLOTS = { [EQUIP_SLOT_POISON] = true, [EQUIP_SLOT_BACKUP_POISON] = true }
local WEAPON_SLOT_SET = {}
for _, slot in ipairs(WEAPON_SLOTS) do WEAPON_SLOT_SET[slot] = true end

local function WornId(slot)
    if GetItemLink(BAG_WORN, slot) == "" then return nil end
    return Id64ToString(GetItemUniqueId(BAG_WORN, slot))
end

local function BagSlots(bagId)
    local size = GetBagSize and GetBagSize(bagId) or 0
    local index = -1
    return function()
        index = index + 1
        if index < size then return index end
    end
end

local function FindById(id)
    for _, bagId in ipairs({ BAG_WORN, BAG_BACKPACK }) do
        for slot in BagSlots(bagId) do
            if GetItemLink(bagId, slot) ~= "" and Id64ToString(GetItemUniqueId(bagId, slot)) == id then
                return bagId, slot
            end
        end
    end
    return nil
end

local function FindByItemId(link)
    local itemId = GetItemLinkItemId(link)
    local fallbackBag, fallbackSlot
    for slot in BagSlots(BAG_BACKPACK) do
        local other = GetItemLink(BAG_BACKPACK, slot)
        if other ~= "" and GetItemLinkItemId(other) == itemId then
            if other == link then return BAG_BACKPACK, slot end
            if not fallbackBag then fallbackBag, fallbackSlot = BAG_BACKPACK, slot end
        end
    end
    return fallbackBag, fallbackSlot
end

local function SlotMatches(slot, item)
    if not item then return GetItemLink(BAG_WORN, slot) == "" end
    if POISON_SLOTS[slot] then
        local worn = GetItemLink(BAG_WORN, slot)
        return worn ~= "" and GetItemLinkItemId(worn) == GetItemLinkItemId(item.link)
    end
    return WornId(slot) == item.id
end

local function IsMythic(link)
    return ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE ~= nil
        and GetItemLinkDisplayQuality(link) == ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE
end

local function SlotLocked(slot)
    return IsLockedWeaponSlot and IsLockedWeaponSlot(slot) == true
end

local function Unequip(slot, report)
    if GetItemLink(BAG_WORN, slot) == "" then return end
    if (GetNumBagFreeSlots(BAG_BACKPACK) or 0) < 1 then
        report.bagFull = true
        return
    end
    if RequestUnequipItem then
        RequestUnequipItem(BAG_WORN, slot)
    else
        ME:CallGame("RequestMoveItem", BAG_WORN, slot, BAG_BACKPACK, FindFirstEmptySlotInBag(BAG_BACKPACK), 1)
    end
end

local function Equip(slot, item, report)
    if SlotMatches(slot, item) then return end
    local bagId, bagSlot = FindById(item.id)
    if bagId == BAG_WORN and bagSlot == slot then return end
    if not bagId and POISON_SLOTS[slot] then bagId, bagSlot = FindByItemId(item.link) end
    if not bagId then
        report.gearMissing[#report.gearMissing + 1] = item.link
        report.gearReported[slot] = true
        return
    end
    RequestEquipItem(bagId, bagSlot, BAG_WORN, slot)
end

local function GearActions(build, report)
    local actions = {}
    local gear = build.gear
    local changesWeapons = false
    for _, slot in ipairs(GEAR_UNEQUIP_ORDER) do
        if not SlotLocked(slot) and not gear[slot] and GetItemLink(BAG_WORN, slot) ~= "" then
            if WEAPON_SLOT_SET[slot] then changesWeapons = true end
            actions[#actions + 1] = function() Unequip(slot, report) end
        end
    end
    for slot, item in pairs(gear) do
        if item.link and IsMythic(item.link) then
            for _, other in ipairs(GEAR_EQUIP_ORDER) do
                local worn = GetItemLink(BAG_WORN, other)
                if other ~= slot and worn ~= "" and IsMythic(worn) and WornId(other) ~= item.id and gear[other] then
                    table.insert(actions, 1, function() Unequip(other, report) end)
                end
            end
        end
    end
    for _, slot in ipairs(GEAR_EQUIP_ORDER) do
        local item = gear[slot]
        if item and item.link and not SlotLocked(slot) and not SlotMatches(slot, item) then
            if WEAPON_SLOT_SET[slot] then changesWeapons = true end
            actions[#actions + 1] = function() Equip(slot, item, report) end
        end
    end
    return actions, changesWeapons
end

local function GearFailures(build, report)
    local failed = 0
    for _, slot in ipairs(GEAR_EQUIP_ORDER) do
        if not SlotLocked(slot) and not report.gearReported[slot] then
            local item = build.gear[slot]
            if item and item.link and not SlotMatches(slot, item) then failed = failed + 1 end
        end
    end
    return failed
end

local RunQuickslots

local function RunActions(actions, index, done)
    if not loading then return end
    if index > #actions then
        done()
        return
    end
    WhenFree(function()
        actions[index]()
        Later(GEAR_STEP_MS, function() RunActions(actions, index + 1, done) end)
    end)
end

local function GearPass(attempt)
    local state = loading
    if not state then return end
    local build, report = state.build, state.report
    local actions, changesWeapons = GearActions(build, report)
    if #actions == 0 then
        report.gearFailed = GearFailures(build, report)
        RunQuickslots()
        return
    end
    local function Start()
        RunActions(actions, 1, function()
            Later(STEP_MS, function()
                if not loading then return end
                if attempt < 2 and GearFailures(build, report) > 0 then
                    GearPass(attempt + 1)
                else
                    report.gearFailed = GearFailures(build, report)
                    RunQuickslots()
                end
            end)
        end)
    end
    if changesWeapons and ArePlayerWeaponsSheathed and not ArePlayerWeaponsSheathed() and TogglePlayerWield then
        TogglePlayerWield()
        Later(800, Start)
    else
        Start()
    end
end

local function RunGearNow()
    local state = loading
    if not state then return end
    if type(state.build.gear) ~= "table" then
        RunQuickslots()
        return
    end
    state.report.gearMissing = {}
    state.report.gearReported = {}
    GearPass(1)
end

--------------------------------------------------
-- Quickslots
--------------------------------------------------
local function QuickslotMatches(slot, entry)
    local slotType = GetSlotType(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) or ACTION_TYPE_NOTHING
    if not entry then return slotType == ACTION_TYPE_NOTHING end
    if slotType ~= entry.t then return false end
    if entry.t == ACTION_TYPE_ITEM then
        local link = GetSlotItemLink(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) or ""
        return link ~= "" and GetItemLinkItemId(link) == GetItemLinkItemId(entry.link or "")
    end
    return (GetSlotBoundId(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) or 0) == entry.id
end

local function RunQuickslotsNow()
    local state = loading
    if not state then return end
    local build, report = state.build, state.report
    local quickslots = build.quickslots
    if type(quickslots) ~= "table" then
        Finish()
        return
    end
    report.quickMissing = {}
    report.quickFailed = 0
    for slot = 1, ACTION_BAR_UTILITY_BAR_SIZE or 8 do
        local entry = quickslots[slot]
        if not QuickslotMatches(slot, entry) then
            local ok = true
            if not entry then
                ok = ME:CallGame("ClearSlot", slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
            elseif entry.t == ACTION_TYPE_ITEM then
                local bagId, bagSlot = FindByItemId(entry.link or "")
                if bagId then
                    ok = ME:CallGame("SelectSlotItem", bagId, bagSlot, slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
                else
                    report.quickMissing[#report.quickMissing + 1] = entry.link or entry.n
                end
            else
                ok = ME:CallGame("SelectSlotSimpleAction", entry.t, entry.id, slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
            end
            if not ok then report.quickFailed = report.quickFailed + 1 end
        end
    end
    Later(STEP_MS, Finish)
end

--------------------------------------------------
-- Pausing
--------------------------------------------------
function Builds:RunSkills() WhenFree(RunSkillsNow) end
RunAttributes = function() WhenFree(RunAttributesNow) end
RunChampion = function() WhenFree(RunChampionNow) end
RunGear = function() WhenFree(RunGearNow) end
RunQuickslots = function() WhenFree(RunQuickslotsNow) end

--------------------------------------------------
-- Loading
--------------------------------------------------
local function BlockReason()
    if IsUnitInCombat("player") then return "You can't load a build in combat." end
    if IsUnitDead("player") then return "You can't load a build while dead." end
    if IsRaidInProgress and IsRaidInProgress() then return "You can't load a build during a trial or arena run." end
    if IsCurrentCampaignVengeanceRuleset and IsCurrentCampaignVengeanceRuleset() then
        return "You can't load a build in a Vengeance campaign."
    end
    return nil
end

local function LoadingLine(build)
    local skillRespec = NeedsSkillRespec(build, (TargetMap(build)))
    local attributeRespec = NeedsAttributeRespec(build)
    local wait = (skillRespec and attributeRespec) and "up to 30 seconds" or "a few seconds"
    Say("Loading |c" .. NAME_COLOR .. build.name .. "|r. This can take " .. wait .. ".")
end

local function Begin(build)
    LoadingLine(build)
    loading = {
        build      = build,
        report     = { linesFailed = {} },
        goldBefore = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) or 0,
    }
    CloseMenus()
    Later(300, function() if loading then Builds:RunSkills() end end)
end


function Builds:Load(build)
    if not IsOn() or type(build) ~= "table" then return end
    if loading then
        Say("Already loading a build.")
        return
    end
    local reason = BlockReason()
    if reason then
        Say(reason)
        return
    end

    Begin(build)
end

--------------------------------------------------
-- Saving
--------------------------------------------------
function Builds:SaveNew(name)
    if not IsOn() then return end
    name = Trim(name)
    if name == "" then name = "Build " .. (#List() + 1) end
    if name:lower() == CLEAN_NAME:lower() or FindByName(name) then
        Say("You already have a build named |c" .. NAME_COLOR .. name .. "|r.")
        return
    end
    local builds = List()
    builds[#builds + 1] = Snapshot(name)
    Say("Saved |c" .. NAME_COLOR .. name .. "|r.")
    RefreshPanel()
end

function Builds:Overwrite(build)
    local index = IndexOf(build)
    if not index then return end
    local fresh = Snapshot(build.name)
    local radialKey = build.key
    for key in pairs(build) do build[key] = nil end
    for key, value in pairs(fresh) do build[key] = value end
    build.key = radialKey
    Say("Saved |c" .. NAME_COLOR .. build.name .. "|r.")
    RefreshPanel()
end

function Builds:Rename(build, name)
    name = Trim(name)
    if name == "" or name == build.name then return end
    local other = FindByName(name)
    if name:lower() == CLEAN_NAME:lower() or (other and other ~= build) then
        Say("You already have a build named |c" .. NAME_COLOR .. name .. "|r.")
        return
    end
    build.name = name
    RefreshPanel()
end

function Builds:Delete(build)
    local index = IndexOf(build)
    if not index then return end
    table.remove(List(), index)
    Say("Deleted |c" .. NAME_COLOR .. build.name .. "|r.")
    local window = LibUser562 and LibUser562.window
    if window and window.PopPage then window.PopPage() end
    RefreshPanel()
end

--------------------------------------------------
-- Details
--------------------------------------------------
local function RespecGold()
    local cost = GetChampionRespecCost and GetChampionRespecCost() or 0
    return ZO_CommaDelimitNumber(cost) .. " gold"
end

local function BuildDetails(build)
    if build.clean then
        return "Refunds all your skill, attribute and champion points, empties both bars and your quickslots, "
            .. "and takes off all your gear, like a brand-new character. Refunding champion points costs "
            .. RespecGold() .. ".\n\nYour mundus stone can't be removed by addons, so you'll need to change it yourself."
    end
    if build.saved then return "Saved: " .. GetDateStringFromTimestamp(build.saved) end
    return ""
end

--------------------------------------------------
-- Overview
--------------------------------------------------
local OVERVIEW_SCENE  = ME.name .. "_BuildOverview"
local OVERVIEW_NAME   = ME.name .. "_BuildOverview"
local FRAME_W         = 1856
local BODY_H          = 1078
local INFO_GAP        = 10
local INFO_W          = 464
local INFO_PAD        = 24
local MAIN_W          = FRAME_W - INFO_GAP - INFO_W
local FRAME_TOP       = 16
local HEADER_H        = 84
local BODY_TOP        = 94
local FRAME_H         = BODY_TOP + BODY_H
local ICON_SIZE       = 60
local SLOT_W          = 112
local ULT_GAP         = 20
local BAR_LABEL_W     = 150
local SKILL_NAME_W    = 108
local ROW_ICON        = 30
local ROW_H           = 34
local TITLE_H         = 42
local ROW_FONT        = 26
local TITLE_FONT      = 32
local GROUP_GAP       = 14
local GRID_GAP        = 40
local COLUMN_TOP      = 340
local LABEL_COLOR     = "BFC7D6"
local COLUMN_MAX      = { 500, 320, 320, 320 }
local COLUMN_GAP_MIN  = 30
local COLUMN_GAP_MAX  = 140
local SIDE_MARGIN     = 40
local SIDE_EDGE       = 80
local BARS_TOP        = 22
local BARS_BOTTOM     = 294
local WHEEL_BAR_GAP   = 50
local WHEEL_BOX       = 56
local WHEEL_ICON      = 48
local WHEEL_RADIUS    = 100
local WEIGHT_STYLE    = {
    [ARMORTYPE_LIGHT]  = { letter = "L", color = "5A8CE6" },
    [ARMORTYPE_MEDIUM] = { letter = "M", color = "5AB45A" },
    [ARMORTYPE_HEAVY]  = { letter = "H", color = "E05A5A" },
}
local NOTE_COLOR      = "A0A0A0"
local PAGE_TOP        = 36
local PAGE_COLUMN_W   = 410
local PAGE_COLUMN_GAP = 50
local DISCIPLINE_STYLE = {
    [CHAMPION_DISCIPLINE_TYPE_WORLD]        = { color = "5AB45A", icon = "EsoUI/Art/Champion/Gamepad/gp_quickmenu_world.dds" },
    [CHAMPION_DISCIPLINE_TYPE_COMBAT]       = { color = "5A8CE6", icon = "EsoUI/Art/Champion/Gamepad/gp_quickmenu_combat.dds" },
    [CHAMPION_DISCIPLINE_TYPE_CONDITIONING] = { color = "E05A5A", icon = "EsoUI/Art/Champion/Gamepad/gp_quickmenu_conditioning.dds" },
}
local ATTRIBUTE_COLORS = {
    [ATTRIBUTE_HEALTH]  = "E05A5A",
    [ATTRIBUTE_MAGICKA] = "5A8CE6",
    [ATTRIBUTE_STAMINA] = "5AB45A",
}

local overview = {}

local function Font(size)
    local sv = ME.savedVariables
    local face = sv and sv.settingsFont or "EsoUI/Common/Fonts/FTN57.otf"
    return string.format("%s|%d|soft-shadow-thick", face, size)
end

local function NewLabel(name, parent, size, color)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(Font(size))
    label:SetColor(ZO_ColorDef:New(color or "FFFFFF"):UnpackRGBA())
    label:SetDrawLevel(5)
    return label
end

local function NewIcon(name, parent, size)
    local icon = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
    icon:SetDimensions(size, size)
    icon:SetDrawLevel(5)
    return icon
end

local function NewBox(name, parent)
    local box = ME:CreateRoundBox(name, parent, 1)
    local opacity = (ME.savedVariables and ME.savedVariables.settingsOpacity or 100) / 100
    box:SetFillColor(0, 0, 0, 0.85 * opacity)
    box:SetCorner(18)
    return box
end

local function CreateInfoTip(parent)
    if not (ZO_ScrollTooltip_Gamepad and ZO_TOOLTIP_STYLES) then return nil end
    local ok, control = pcall(function()
        return WINDOW_MANAGER:CreateControlFromVirtual(OVERVIEW_NAME .. "InfoTip", parent, "ZO_ScrollTooltip_Gamepad")
    end)
    if not (ok and control) then return nil end
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, INFO_PAD, INFO_PAD)
    control:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, -INFO_PAD - 30, -INFO_PAD)

    local style = {}
    local base = ZO_TOOLTIP_STYLES.tooltip
    if type(base) == "table" then
        for k, v in pairs(base) do style[k] = v end
    end
    style.width = INFO_W - INFO_PAD * 2 - 30
    local styles = setmetatable({ myExtrasOverviewTip = style }, { __index = ZO_TOOLTIP_STYLES })
    local initOk = pcall(function() ZO_ScrollTooltip_Gamepad:Initialize(control, styles, "myExtrasOverviewTip") end)
    if not initOk then
        control:SetHidden(true)
        return nil
    end
    control.useFadeGradient = false
    local indicator = control.scrollIndicator or control:GetNamedChild("ScrollIndicator")
    if indicator then
        indicator:ClearAnchors()
        indicator:SetAnchor(CENTER, parent, RIGHT, -INFO_PAD - 4, 0)
    end
    return control
end

local function CreateOverview()
    if overview.root then return end
    local root = WINDOW_MANAGER:CreateTopLevelWindow(OVERVIEW_NAME)
    root:SetAnchorFill(GuiRoot)
    root:SetDrawTier(DT_HIGH)
    root:SetHidden(true)
    overview.root = root

    local frame = WINDOW_MANAGER:CreateControl(OVERVIEW_NAME .. "Frame", root, CT_CONTROL)
    frame:SetDimensions(FRAME_W, FRAME_H)
    frame:SetAnchor(TOP, root, TOP, 0, FRAME_TOP)
    overview.frame = frame

    local header = NewBox(OVERVIEW_NAME .. "Header", frame)
    header.control:SetAnchor(TOPLEFT, frame, TOPLEFT, 0, 0)
    header.control:SetDimensions(FRAME_W, HEADER_H)
    overview.header = header

    overview.title = NewLabel(OVERVIEW_NAME .. "Title", frame, 40)
    overview.title:SetAnchor(TOP, frame, TOP, 0, 6)
    overview.saved = NewLabel(OVERVIEW_NAME .. "Saved", frame, 22, "BFC7D6")
    overview.saved:SetAnchor(TOP, overview.title, BOTTOM, 0, 2)

    local body = NewBox(OVERVIEW_NAME .. "Body", frame)
    body.control:SetAnchor(TOPLEFT, frame, TOPLEFT, 0, BODY_TOP)
    body.control:SetDimensions(MAIN_W, BODY_H)
    overview.body = body

    local infoBox = ME:CreateRoundBox(OVERVIEW_NAME .. "InfoBox", frame, 0)
    infoBox:SetFillColor(0, 0, 0, 0.85 * ((ME.savedVariables and ME.savedVariables.settingsOpacity or 100) / 100))
    infoBox:SetCorner(18)
    infoBox.control:SetAnchor(TOPLEFT, frame, TOPLEFT, MAIN_W + INFO_GAP, BODY_TOP)
    infoBox.control:SetDimensions(INFO_W, BODY_H)
    overview.infoBox = infoBox
    overview.info = CreateInfoTip(infoBox.control)
    local area = body.control

    local first, last = SlotRange()
    local barW = (last - first + 1) * SLOT_W + ULT_GAP
    local barsGroup = WINDOW_MANAGER:CreateControl(OVERVIEW_NAME .. "BarsGroup", area, CT_CONTROL)
    barsGroup:SetDimensions(barW, BARS_BOTTOM - BARS_TOP)
    overview.barsGroup = barsGroup
    overview.barW = barW

    overview.bars = {}
    overview.barLabels = {}
    for barIndex, category in ipairs(BAR_CATEGORIES) do
        local bar = { slots = {} }
        local top = (barIndex - 1) * 138
        bar.label = NewLabel(OVERVIEW_NAME .. "BarLabel" .. barIndex, barsGroup, 28, LABEL_COLOR)
        bar.label:SetText(BAR_NAMES[category])
        bar.label:SetDimensions(BAR_LABEL_W, 40)
        bar.label:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        bar.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        bar.label:SetAnchor(TOPRIGHT, barsGroup, TOPLEFT, -24, top + (ICON_SIZE + 8 - 40) / 2)
        overview.barLabels[#overview.barLabels + 1] = bar.label
        local x = 0
        for slot = first, last do
            if slot == last then x = x + ULT_GAP end
            local slotName = OVERVIEW_NAME .. "Bar" .. barIndex .. "Slot" .. slot
            local frameBox = ME:CreateRoundBox(slotName .. "Box", barsGroup, 3)
            frameBox:SetFillColor(0.12, 0.12, 0.12, 1)
            frameBox:SetCorner(8)
            frameBox.control:SetDimensions(ICON_SIZE + 8, ICON_SIZE + 8)
            frameBox.control:SetAnchor(TOPLEFT, barsGroup, TOPLEFT, x + (SLOT_W - ICON_SIZE) / 2 - 4, top)
            local icon = NewIcon(slotName .. "Icon", barsGroup, ICON_SIZE)
            icon:SetAnchor(CENTER, frameBox.control, CENTER, 0, 0)
            local name = NewLabel(slotName .. "Name", barsGroup, 22)
            name:SetDimensions(SKILL_NAME_W, 60)
            name:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            name:SetVerticalAlignment(TEXT_ALIGN_TOP)
            name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            name:SetMaxLineCount(2)
            name:SetAnchor(TOP, frameBox.control, BOTTOM, 0, 6)
            bar.slots[slot] = { box = frameBox, icon = icon, name = name }
            x = x + SLOT_W
        end
        overview.bars[category] = bar
    end

    local wheelSize = WHEEL_RADIUS * 2 + WHEEL_BOX
    local wheel = WINDOW_MANAGER:CreateControl(OVERVIEW_NAME .. "Wheel", area, CT_CONTROL)
    wheel:SetDimensions(wheelSize, wheelSize)
    overview.wheel = wheel
    overview.wheelSize = wheelSize
    local wheelTitle = NewLabel(OVERVIEW_NAME .. "WheelTitle", wheel, 28, LABEL_COLOR)
    wheelTitle:SetText("Quickslots")
    wheelTitle:SetAnchor(CENTER, wheel, CENTER, 0, 0)
    overview.quickslots = {}
    for index, slot in ipairs(QUICKSLOT_ORDER) do
        local slotName = OVERVIEW_NAME .. "Quick" .. slot
        local box = ME:CreateRoundBox(slotName .. "Box", wheel, 3)
        box:SetCorner(8)
        local icon = NewIcon(slotName .. "Icon", wheel, WHEEL_ICON)
        icon:SetAnchor(CENTER, box.control, CENTER, 0, 0)
        overview.quickslots[slot] = { box = box, icon = icon, index = index }
    end

    local count = 0
    local cursor = {}
    overview.columns = {}
    for i = 1, #COLUMN_MAX do
        local column = WINDOW_MANAGER:CreateControl(OVERVIEW_NAME .. "Column" .. i, area, CT_CONTROL)
        column:SetDimensions(COLUMN_MAX[i], 10)
        column:SetAnchor(TOPLEFT, area, TOPLEFT, 0, COLUMN_TOP)
        overview.columns[i] = { control = column, labels = {} }
    end

    local function Track(column, label, x)
        local list = overview.columns[column].labels
        list[#list + 1] = { label = label, x = x }
    end

    local shifted = nil

    local function Remember(control, parent, x, y)
        if shifted then shifted[#shifted + 1] = { control = control, parent = parent, x = x, y = y } end
    end

    local function Title(column, text, color)
        count = count + 1
        local parent = overview.columns[column].control
        local y = cursor[column] or 0
        local label = NewLabel(OVERVIEW_NAME .. "Title" .. count, parent, TITLE_FONT, color or LABEL_COLOR)
        label:SetText(text or "")
        label:SetDimensions(COLUMN_MAX[column], TITLE_H)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetMaxLineCount(1)
        label:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, y)
        Remember(label, parent, 0, y)
        Track(column, label, 0)
        cursor[column] = y + TITLE_H
        return label
    end

    local function Row(column)
        count = count + 1
        local parent = overview.columns[column].control
        local y = cursor[column] or 0
        local row = {}
        row.icon = NewIcon(OVERVIEW_NAME .. "RowIcon" .. count, parent, ROW_ICON)
        row.icon:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, y + (ROW_H - ROW_ICON) / 2)
        row.name = NewLabel(OVERVIEW_NAME .. "RowName" .. count, parent, ROW_FONT)
        row.name:SetDimensions(COLUMN_MAX[column] - ROW_ICON - 10, ROW_H)
        row.name:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        row.name:SetMaxLineCount(1)
        row.name:SetAnchor(TOPLEFT, parent, TOPLEFT, ROW_ICON + 10, y)
        Remember(row.icon, parent, 0, y + (ROW_H - ROW_ICON) / 2)
        Remember(row.name, parent, ROW_ICON + 10, y)
        Track(column, row.name, ROW_ICON + 10)
        cursor[column] = y + ROW_H
        return row
    end

    local function Gap(column, size)
        cursor[column] = (cursor[column] or 0) + size
    end

    overview.gear = {}
    Title(1, "Weapons")
    for i, slot in ipairs(WEAPON_SLOTS) do
        if i == 4 then Gap(1, 8) end
        overview.gear[slot] = Row(1)
    end
    Gap(1, GROUP_GAP)
    Title(1, "Armor")
    for _, slot in ipairs(ARMOR_SLOTS) do overview.gear[slot] = Row(1) end
    Gap(1, GROUP_GAP)
    Title(1, "Jewelry")
    for _, slot in ipairs(JEWELRY_SLOTS) do overview.gear[slot] = Row(1) end

    Title(2, "Class Skills")
    overview.lines = {}
    for i = 1, 3 do overview.lines[i] = Row(2) end
    Gap(2, GROUP_GAP)
    Title(2, "Class Mastery")
    local masteryCount = 0
    local classType = SKILLS_DATA_MANAGER:GetSkillTypeData(SKILL_TYPE_CLASS)
    if classType then
        for _, lineData in classType:SkillLineIterator() do
            local isMastery = lineData.IsClassMastery and lineData:IsClassMastery()
            if isMastery and lineData.GetClassId and lineData:GetClassId() == GetUnitClassId("player") then
                for _, skillData in lineData:SkillIterator() do
                    if skillData:IsPassive() then masteryCount = masteryCount + 1 end
                end
            end
        end
    end
    overview.masteryBase = cursor[2] or 0
    overview.mastery = {}
    for i = 1, zo_max(1, masteryCount) do overview.mastery[i] = Row(2) end

    Title(3, "Attributes")
    overview.attributes = {}
    for _, attribute in ipairs(ATTRIBUTES) do
        local row = Row(3)
        row.icon:SetHidden(true)
        row.name:ClearAnchors()
        row.name:SetAnchor(TOPLEFT, row.icon, TOPLEFT, 0, -(ROW_H - ROW_ICON) / 2)
        local list = overview.columns[3].labels
        list[#list].x = 0
        overview.attributes[attribute] = row.name
    end

    Title(4, "Mundus")
    overview.mundus = {}
    for i = 1, 2 do overview.mundus[i] = Row(4) end

    overview.sideTop = zo_max(cursor[3] or 0, cursor[4] or 0)
    local gridTop = zo_max(cursor[2] or 0, overview.sideTop) + GRID_GAP
    overview.gridTop = gridTop
    for i = 2, 4 do cursor[i] = gridTop end
    shifted = {}
    overview.shifted = shifted

    overview.champion = {}
    local cpFirst, cpLast = GetAssignableChampionBarStartAndEndSlots()
    local lastDiscipline
    for slot = cpFirst or 1, cpLast or 0 do
        local disciplineId = GetRequiredChampionDisciplineIdForSlot(slot, HOTBAR_CATEGORY_CHAMPION)
        if disciplineId ~= lastDiscipline then
            local column = zo_min(4, 2 + #overview.champion)
            local style = DISCIPLINE_STYLE[GetChampionDisciplineType(disciplineId)] or {}
            overview.champion[#overview.champion + 1] = {
                disciplineId = disciplineId,
                column = column,
                title = Title(column, "", style.color),
                name = ZO_CachedStrFormat("<<C:1>>", GetChampionDisciplineName(disciplineId)),
                icon = style.icon,
                rows = {},
            }
            lastDiscipline = disciplineId
        end
        local group = overview.champion[#overview.champion]
        group.rows[slot] = Row(group.column)
    end
    for disciplineIndex = 1, GetNumChampionDisciplines() do
        local disciplineId = GetChampionDisciplineId(disciplineIndex)
        for _, group in ipairs(overview.champion) do
            if group.disciplineId == disciplineId then
                local count = 0
                for skillIndex = 1, GetNumChampionDisciplineSkills(disciplineIndex) do
                    local skillId = GetChampionSkillId(disciplineIndex, skillIndex)
                    if skillId and not CanChampionSkillTypeBeSlotted(GetChampionSkillType(skillId)) then
                        count = count + 1
                    end
                end
                group.passiveMax = count
            end
        end
    end
    local cpBottom = 0
    for i = 2, 4 do cpBottom = zo_max(cpBottom, cursor[i] or 0) end
    overview.lowerTop = cpBottom + GROUP_GAP
    local lower = WINDOW_MANAGER:CreateControl(OVERVIEW_NAME .. "Lower", area, CT_CONTROL)
    overview.lower = lower
    overview.lowerH = ROW_H + 8 + TITLE_H + 26 + 4 * ROW_H
    local function CenterLabel(name, size, color)
        local label = NewLabel(OVERVIEW_NAME .. name, lower, size, color)
        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetMaxLineCount(1)
        return label
    end
    overview.lowerPassives = CenterLabel("LowerPassives", ROW_FONT)
    overview.statsTitle = CenterLabel("StatsTitle", TITLE_FONT, LABEL_COLOR)
    overview.statsTitle:SetText("Stats")
    overview.statsNote = CenterLabel("StatsNote", 20, NOTE_COLOR)
    overview.statCells = {}
    local grid = {
        { STAT_HEALTH_MAX, STAT_POWER, STAT_PHYSICAL_PENETRATION },
        { STAT_MAGICKA_MAX, STAT_SPELL_POWER, STAT_SPELL_PENETRATION },
        { STAT_STAMINA_MAX, STAT_CRITICAL_STRIKE, STAT_PHYSICAL_RESIST },
        { false, STAT_SPELL_CRITICAL, STAT_SPELL_RESIST },
    }
    for rowIndex, list in ipairs(grid) do
        for columnIndex, stat in ipairs(list) do
            count = count + 1
            local cell = { label = CenterLabel("StatCell" .. count, 22), row = rowIndex, column = columnIndex }
            if stat then cell.stat = stat else cell.effects = true end
            overview.statCells[#overview.statCells + 1] = cell
        end
    end

    local pageView = WINDOW_MANAGER:CreateControl(OVERVIEW_NAME .. "Passives", area, CT_CONTROL)
    pageView:SetAnchorFill(area)
    pageView:SetHidden(true)
    overview.passiveView = pageView
    local groups = #overview.champion
    local pageLeft = (MAIN_W - (groups * PAGE_COLUMN_W + (groups - 1) * PAGE_COLUMN_GAP)) / 2
    local pageRowH, pageIcon, pageFont, pageGap = 48, 40, 36, 12
    local pageTitleFont, pageTitleH = 44, 56
    overview.page = { rowH = pageRowH, icon = pageIcon, gap = pageGap, titleH = pageTitleH }
    for index, group in ipairs(overview.champion) do
        local x = pageLeft + (index - 1) * (PAGE_COLUMN_W + PAGE_COLUMN_GAP)
        local style = DISCIPLINE_STYLE[GetChampionDisciplineType(group.disciplineId)] or {}
        count = count + 1
        local title = NewLabel(OVERVIEW_NAME .. "PageTitle" .. count, pageView, pageTitleFont, style.color or LABEL_COLOR)
        title:SetDimensions(PAGE_COLUMN_W, pageTitleH)
        title:SetAnchor(TOPLEFT, pageView, TOPLEFT, x, PAGE_TOP)
        title:SetText(group.name .. " Passives")
        group.pageTitle = title
        group.pageRows = {}
        for i = 1, zo_max(1, group.passiveMax or 0) do
            count = count + 1
            local top = PAGE_TOP + pageTitleH + 8 + (i - 1) * pageRowH
            local row = { rowH = pageRowH, iconSize = pageIcon, gap = pageGap }
            row.icon = NewIcon(OVERVIEW_NAME .. "PageIcon" .. count, pageView, pageIcon)
            row.icon:SetAnchor(TOPLEFT, pageView, TOPLEFT, x, top + (pageRowH - pageIcon) / 2)
            row.name = NewLabel(OVERVIEW_NAME .. "PageName" .. count, pageView, pageFont)
            row.name:SetDimensions(PAGE_COLUMN_W - pageIcon - pageGap, pageRowH)
            row.name:SetVerticalAlignment(TEXT_ALIGN_CENTER)
            row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            row.name:SetMaxLineCount(1)
            row.name:SetAnchor(TOPLEFT, pageView, TOPLEFT, x + pageIcon + pageGap, top)
            row.icon:SetHidden(true)
            row.name:SetHidden(true)
            group.pageRows[i] = row
        end
    end

    shifted = nil
    local contentBottom = cursor[1] or 0
    local fewest = (overview.gridTop or 0) - (#overview.mastery - 1) * ROW_H
    for i = 2, #COLUMN_MAX do
        contentBottom = zo_max(contentBottom, (cursor[i] or 0) - (overview.gridTop or 0) + zo_max(fewest, overview.sideTop + GRID_GAP))
    end
    local bodyH = zo_max(BODY_H, COLUMN_TOP + contentBottom + 32)
    body.control:SetDimensions(MAIN_W, bodyH)
    infoBox.control:SetDimensions(INFO_W, bodyH)
    frame:SetDimensions(FRAME_W, BODY_TOP + bodyH)
    overview.frameH = BODY_TOP + bodyH
    overview.bodyH = bodyH
    overview.baseBodyH = bodyH

    local fragment = ZO_SimpleSceneFragment:New(root)
    local scene = ZO_Scene:New(OVERVIEW_SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_NO_KEYBIND_BACKGROUND_WINDOW)
    scene:AddFragment(fragment)
    overview.keybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name     = "View Passives",
            keybind  = "UI_SHORTCUT_PRIMARY",
            visible  = function() return overview.SelectedGroup ~= nil and overview.SelectedGroup() ~= nil end,
            callback = function() if overview.OpenPassives then overview.OpenPassives() end end,
        },
        {
            name     = GetString(SI_GAMEPAD_BACK_OPTION),
            keybind  = "UI_SHORTCUT_NEGATIVE",
            callback = function()
                if overview.view == "passives" and overview.ClosePassives then
                    overview.ClosePassives()
                else
                    SCENE_MANAGER:HideCurrentScene()
                end
            end,
        },
    }
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            KEYBIND_STRIP:AddKeybindButtonGroup(overview.keybinds)
        elseif newState == SCENE_SHOWN then
            if overview.OnShown then overview.OnShown() end
        elseif newState == SCENE_HIDING then
            if overview.OnHiding then overview.OnHiding() end
        elseif newState == SCENE_HIDDEN then
            KEYBIND_STRIP:RemoveKeybindButtonGroup(overview.keybinds)
        end
    end)
    overview.scene = scene
end

local function SlotAbility(entry)
    if type(entry) ~= "table" then return nil end
    local abilityId = (entry.s and entry.s ~= 0 and entry.s) or entry.a
    local skillData = FindSkill(entry)
    if skillData and IsCrafted(skillData) then
        local craftedId = skillData:GetCraftedAbilityId()
        if abilityId == craftedId or not abilityId or abilityId == 0 then
            abilityId = GetAbilityIdForCraftedAbilityId(craftedId)
        end
    end
    return abilityId
end

local function GearNote(link)
    local parts = {}
    local weight = WEIGHT_STYLE[GetItemLinkArmorType(link)]
    if weight then parts[#parts + 1] = "|c" .. weight.color .. weight.letter .. "|r" end
    local trait = GetItemLinkTraitInfo(link)
    if trait and trait ~= ITEM_TRAIT_TYPE_NONE then
        parts[#parts + 1] = "|c" .. NOTE_COLOR .. GetString("SI_ITEMTRAITTYPE", trait) .. "|r"
    end
    if #parts == 0 then return "" end
    return "  |c" .. NOTE_COLOR .. "(|r" .. table.concat(parts, "|c" .. NOTE_COLOR .. ", |r") .. "|c" .. NOTE_COLOR .. ")|r"
end

local function EmptyRow(row, text, icon)
    row.icon:SetTexture(icon or "")
    row.icon:SetColor(1, 1, 1, 0.35)
    row.icon:SetHidden(icon == nil or icon == "")
    row.name:SetText(text or "")
    row.name:SetColor(ZO_ColorDef:New(EMPTY_COLOR):UnpackRGBA())
end

local function FitOverview()
    local rootW, rootH = GuiRoot:GetDimensions()
    local scale = math.min(1, (rootW - 40) / FRAME_W, (rootH - FRAME_TOP - 90) / (overview.frameH or FRAME_H))
    overview.frame:SetScale(scale)
end

local function FillOverview(build)
    FitOverview()
    overview.build = build
    local accent = ZO_ColorDef:New(ME:AccentHex())
    overview.title:SetText(build.name)
    overview.title:SetColor(accent:UnpackRGBA())
    if build.saved then
        overview.saved:SetText("Saved: " .. GetDateStringFromTimestamp(build.saved))
    else
        overview.saved:SetText("")
    end

    local first, last = SlotRange()
    for _, category in ipairs(BAR_CATEGORIES) do
        local saved = build.bars and build.bars[category] or {}
        local bar = overview.bars[category]
        for slot = first, last do
            local entry = saved[slot]
            local abilityId = SlotAbility(entry)
            local view = bar.slots[slot]
            if abilityId and abilityId ~= 0 then
                view.icon:SetTexture(GetAbilityIcon(abilityId))
                view.icon:SetHidden(false)
                view.name:SetText(SkillName(abilityId) or "")
                view.name:SetColor(1, 1, 1, 1)
            else
                view.icon:SetHidden(true)
                view.name:SetText("Empty")
                view.name:SetColor(ZO_ColorDef:New(EMPTY_COLOR):UnpackRGBA())
            end
        end
    end

    local lines = build.lines or {}
    if build.clean then lines = ClassLines() end
    for i = 1, 3 do
        local row = overview.lines[i]
        local lineData = lines[i] and SKILLS_DATA_MANAGER:GetSkillLineDataById(lines[i])
        if lineData then
            local icon = lineData.GetPlatformClassIcon and lineData:GetPlatformClassIcon()
            row.icon:SetTexture(icon or "")
            row.icon:SetHidden(icon == nil)
            row.name:SetText(LineName(lineData))
            row.name:SetHidden(false)
        else
            row.icon:SetHidden(true)
            row.name:SetHidden(true)
        end
    end

    local mastery, masteryIcon = {}, nil
    if not build.clean then
        for _, entry in ipairs(build.skills or {}) do
            local lineData = entry.l and SKILLS_DATA_MANAGER:GetSkillLineDataById(entry.l)
            local isMastery = lineData and lineData.IsClassMastery and lineData:IsClassMastery()
            local skillData = isMastery and lineData:GetSkillDataByIndex(entry.i)
            if skillData and skillData:IsPassive() then
                local progression = skillData:GetProgressionData(entry.r or 1)
                local abilityId = progression and progression:GetAbilityId() or entry.a
                if abilityId and abilityId ~= 0 then
                    mastery[#mastery + 1] = abilityId
                    masteryIcon = masteryIcon or (lineData.GetPlatformClassIcon and lineData:GetPlatformClassIcon())
                end
            end
        end
    end
    overview.masteryList = mastery
    local masteryRows = zo_max(1, #mastery)
    local newGrid = zo_max((overview.masteryBase or 0) + masteryRows * ROW_H, overview.sideTop or 0) + GRID_GAP
    local shift = newGrid - (overview.gridTop or newGrid)
    overview.gridShift = shift
    for _, anchor in ipairs(overview.shifted or {}) do
        anchor.control:ClearAnchors()
        anchor.control:SetAnchor(TOPLEFT, anchor.parent, TOPLEFT, anchor.x, anchor.y + shift)
    end
    for i, row in ipairs(overview.mastery) do
        local abilityId = mastery[i]
        if abilityId then
            row.icon:SetTexture(masteryIcon or "")
            row.icon:SetColor(1, 1, 1, 1)
            row.icon:SetHidden(masteryIcon == nil)
            row.name:SetText(SkillName(abilityId) or "")
            row.name:SetColor(1, 1, 1, 1)
            row.name:SetHidden(false)
        elseif i == 1 then
            EmptyRow(row, "None")
            row.name:SetHidden(false)
        else
            row.icon:SetHidden(true)
            row.name:SetHidden(true)
        end
    end

    for _, attribute in ipairs(ATTRIBUTES) do
        local points = build.attributes and build.attributes[attribute] or 0
        overview.attributes[attribute]:SetText("|c" .. ATTRIBUTE_COLORS[attribute] .. ATTRIBUTE_NAMES[attribute] .. "|r  " .. points)
    end

    local stones = build.mundus or {}
    for i = 1, 2 do
        local row = overview.mundus[i]
        local stone = stones[i]
        if stone then
            row.icon:SetTexture(ZO_STAT_MUNDUS_ICONS and ZO_STAT_MUNDUS_ICONS[stone] or "")
            row.icon:SetHidden(false)
            row.name:SetText(MundusName(stone))
            row.name:SetColor(1, 1, 1, 1)
            row.name:SetHidden(false)
        elseif i == 1 then
            row.icon:SetHidden(true)
            row.name:SetText(build.clean and "Stays as it is" or "None")
            row.name:SetColor(ZO_ColorDef:New(EMPTY_COLOR):UnpackRGBA())
            row.name:SetHidden(false)
        else
            row.icon:SetHidden(true)
            row.name:SetHidden(true)
        end
    end

    local gear = build.gear or {}
    for slot, row in pairs(overview.gear) do
        local item = gear[slot]
        if item and item.link and item.link ~= "" then
            local name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(item.link))
            row.icon:SetTexture(GetItemLinkIcon(item.link))
            row.icon:SetColor(1, 1, 1, 1)
            row.name:SetText(GetItemQualityColor(GetItemLinkDisplayQuality(item.link)):Colorize(name) .. GearNote(item.link))
        else
            EmptyRow(row, GetString("SI_EQUIPSLOT", slot),
                ZO_Character_GetEmptyEquipSlotTexture and ZO_Character_GetEmptyEquipSlotTexture(slot))
        end
    end

    local quickslots = build.quickslots or {}
    for slot, view in pairs(overview.quickslots) do
        local entry = quickslots[slot]
        if entry and (entry.icon or "") ~= "" then
            view.icon:SetTexture(entry.icon)
            view.icon:SetHidden(false)
            view.box:SetFillColor(0.12, 0.12, 0.12, 1)
            view.box:SetEdgeColor(0.55, 0.55, 0.55, 1)
        else
            view.icon:SetHidden(true)
            view.box:SetFillColor(0.12, 0.12, 0.12, 0.45)
            view.box:SetEdgeColor(0.55, 0.55, 0.55, 0.35)
        end
    end

    local champion = build.champion or {}
    local stars = champion.stars or {}
    for _, group in ipairs(overview.champion) do
        local spent = champion.spent and champion.spent[group.disciplineId] or 0
        group.title:SetText(group.name .. "  |cFFFFFF" .. spent .. "|r")
        for slot, row in pairs(group.rows) do
            local skillId = stars[slot]
            if skillId and skillId ~= 0 then
                row.icon:SetTexture(group.icon or "")
                row.icon:SetColor(1, 1, 1, 1)
                row.icon:SetHidden(group.icon == nil)
                row.name:SetText(ZO_CachedStrFormat(SI_CHAMPION_STAR_NAME, GetChampionSkillName(skillId)))
                row.name:SetColor(1, 1, 1, 1)
            else
                EmptyRow(row, "Empty")
            end
        end
    end

    local slotted = {}
    for _, skillId in pairs(stars) do slotted[skillId] = true end
    local points = champion.points or {}
    local passives = {}
    for disciplineIndex = 1, GetNumChampionDisciplines() do
        local disciplineId = GetChampionDisciplineId(disciplineIndex)
        local list = {}
        for skillIndex = 1, GetNumChampionDisciplineSkills(disciplineIndex) do
            local skillId = GetChampionSkillId(disciplineIndex, skillIndex)
            local spent = skillId and points[skillId] or 0
            if spent > 0 and not slotted[skillId] and not CanChampionSkillTypeBeSlotted(GetChampionSkillType(skillId)) then
                list[#list + 1] = { id = skillId, points = spent }
            end
        end
        passives[disciplineId] = list
    end
    local totalPassives = 0
    for _, group in ipairs(overview.champion) do
        local list = passives[group.disciplineId] or {}
        group.passiveList = list
        totalPassives = totalPassives + #list
        for i, pageRow in ipairs(group.pageRows) do
            local star = list[i]
            pageRow.star = star
            if star then
                local name = ZO_CachedStrFormat(SI_CHAMPION_STAR_NAME, GetChampionSkillName(star.id))
                local maxPoints = GetChampionSkillMaxPoints(star.id) or star.points
                pageRow.icon:SetTexture(group.icon or "")
                pageRow.icon:SetColor(1, 1, 1, 1)
                pageRow.icon:SetHidden(group.icon == nil)
                pageRow.name:SetText(name .. "  |c" .. NOTE_COLOR .. star.points .. "/" .. maxPoints .. "|r")
                pageRow.name:SetColor(1, 1, 1, 1)
                pageRow.name:SetHidden(false)
            elseif i == 1 then
                EmptyRow(pageRow, "None")
                pageRow.name:SetHidden(false)
            else
                pageRow.icon:SetHidden(true)
                pageRow.name:SetHidden(true)
            end
        end
    end

    local button = ZO_Keybindings_GetHighestPriorityBindingStringFromAction
        and ZO_Keybindings_GetHighestPriorityBindingStringFromAction("UI_SHORTCUT_PRIMARY", KEYBIND_TEXT_OPTIONS_FULL_NAME, KEYBIND_TEXTURE_OPTIONS_EMBED_MARKUP)
    overview.primaryButton = button
    overview.lowerPassives:SetText((button and (button .. " ") or "") .. "View Passives (" .. totalPassives .. ")")
    if totalPassives > 0 then
        overview.lowerPassives:SetColor(1, 1, 1, 1)
    else
        overview.lowerPassives:SetColor(ZO_ColorDef:New(EMPTY_COLOR):UnpackRGBA())
    end

    local stats = build.stats
    local note
    if build.clean then
        note = "Clean doesn't have stats."
    elseif type(stats) ~= "table" then
        note = "Save over this build to see its stats."
    else
        note = "As of when this build was saved, including any buffs, debuffs and food you had."
    end
    overview.statsNote:SetText(note)
    local showStats = type(stats) == "table" and not build.clean
    for _, cell in ipairs(overview.statCells) do
        local label = cell.label
        label:SetHidden(not showStats)
        if showStats and cell.effects then
            local effects = build.effects or {}
            label:SetText("|c" .. LABEL_COLOR .. "Active Effects|r  " .. #effects)
            label:SetColor(1, 1, 1, 1)
        elseif showStats then
            local value = stats[cell.stat] or 0
            local text = ZO_CommaDelimitNumber(value)
            if cell.stat == STAT_CRITICAL_STRIKE or cell.stat == STAT_SPELL_CRITICAL then
                text = zo_strformat(SI_STAT_VALUE_PERCENT, GetCriticalStrikeChance(value))
            end
            label:SetText("|c" .. LABEL_COLOR .. GetString("SI_DERIVEDSTATS", cell.stat) .. "|r  " .. text)
            label:SetColor(1, 1, 1, 1)
        end
    end

    overview.lowerY = overview.lowerTop + (overview.gridShift or 0)
    local needed = COLUMN_TOP + overview.lowerY + overview.lowerH + 24
    local bodyH = zo_max(overview.baseBodyH or BODY_H, needed)
    if bodyH ~= overview.bodyH then
        overview.bodyH = bodyH
        overview.body.control:SetDimensions(MAIN_W, bodyH)
        overview.infoBox.control:SetDimensions(INFO_W, bodyH)
        overview.frame:SetDimensions(FRAME_W, BODY_TOP + bodyH)
        overview.frameH = BODY_TOP + bodyH
        FitOverview()
    end
end

local function TextWidth(label, text)
    local width = label:GetStringWidth(text) or 0
    local scale = GetUIGlobalScale and GetUIGlobalScale() or 1
    if scale > 0 then width = width / scale end
    if width <= 0 then return label:GetWidth() end
    return width
end

local function SizeWheel(size)
    local scale = size / (WHEEL_RADIUS * 2 + WHEEL_BOX)
    local radius = WHEEL_RADIUS * scale
    local boxSize = zo_round(WHEEL_BOX * scale)
    local iconSize = zo_round(WHEEL_ICON * scale)
    overview.wheel:SetDimensions(size, size)
    for _, view in pairs(overview.quickslots) do
        local angle = math.rad(-90 + (view.index - 1) * 45)
        view.box.control:ClearAnchors()
        view.box.control:SetDimensions(boxSize, boxSize)
        view.box.control:SetAnchor(CENTER, overview.wheel, CENTER, math.cos(angle) * radius, math.sin(angle) * radius)
        view.icon:SetDimensions(iconSize, iconSize)
    end
end

local function LayoutTop()
    local labelW = 0
    for _, label in ipairs(overview.barLabels) do
        labelW = zo_max(labelW, TextWidth(label, label:GetText() or ""))
    end
    labelW = zo_min(zo_ceil(labelW), BAR_LABEL_W)
    local size = overview.wheelSize
    local group = size + WHEEL_BAR_GAP + labelW + 24 + overview.barW
    local left = (MAIN_W - group) / 2
    local middle = (BARS_TOP + BARS_BOTTOM) / 2
    SizeWheel(size)
    overview.wheel:ClearAnchors()
    overview.wheel:SetAnchor(CENTER, overview.body.control, TOPLEFT, left + size / 2, middle)
    overview.barsGroup:ClearAnchors()
    overview.barsGroup:SetAnchor(TOPLEFT, overview.body.control, TOPLEFT, left + size + WHEEL_BAR_GAP + labelW + 24, BARS_TOP)
end

local function LayoutColumns()
    local widths, total = {}, 0
    for i, column in ipairs(overview.columns) do
        local width = 0
        for _, entry in ipairs(column.labels) do
            local label = entry.label
            local text = label:GetText() or ""
            if not label:IsControlHidden() and text ~= "" then
                width = zo_max(width, entry.x + TextWidth(label, text))
            end
        end
        widths[i] = zo_min(zo_ceil(width), COLUMN_MAX[i])
        total = total + widths[i]
    end

    local spaces = #widths - 1
    local edge = SIDE_EDGE
    local gap = (MAIN_W - 2 * edge - total) / spaces
    if gap > COLUMN_GAP_MAX then
        gap = COLUMN_GAP_MAX
        edge = (MAIN_W - total - gap * spaces) / 2
    elseif gap < COLUMN_GAP_MIN then
        gap = COLUMN_GAP_MIN
        edge = zo_max(SIDE_MARGIN, (MAIN_W - total - gap * spaces) / 2)
    end

    local x = edge
    local starts = {}
    for i, column in ipairs(overview.columns) do
        column.control:ClearAnchors()
        column.control:SetAnchor(TOPLEFT, overview.body.control, TOPLEFT, x, COLUMN_TOP)
        column.control:SetWidth(widths[i])
        starts[i] = x
        x = x + widths[i] + gap
    end
    LayoutTop()

    local lower = overview.lower
    if lower and starts[2] and starts[4] then
        local left = starts[2]
        local width = zo_max(starts[4] + widths[4], MAIN_W - starts[1]) - left
        lower:ClearAnchors()
        lower:SetAnchor(TOPLEFT, overview.body.control, TOPLEFT, left, COLUMN_TOP + (overview.lowerY or overview.lowerTop or 0))
        lower:SetDimensions(width, overview.lowerH)
        local function Place(label, x0, y0, w, h)
            label:ClearAnchors()
            label:SetDimensions(w, h)
            label:SetAnchor(TOPLEFT, lower, TOPLEFT, x0, y0)
        end
        Place(overview.lowerPassives, 0, 0, width, ROW_H)
        Place(overview.statsTitle, 0, ROW_H + 8, width, TITLE_H)
        Place(overview.statsNote, 0, ROW_H + 8 + TITLE_H, width, 26)
        local cellW = width / 3
        local gridTop = ROW_H + 8 + TITLE_H + 26
        for _, cell in ipairs(overview.statCells) do
            Place(cell.label, (cell.column - 1) * cellW, gridTop + (cell.row - 1) * ROW_H, cellW, ROW_H)
        end
    end

    local page, pageView = overview.page, overview.passiveView
    if page and pageView then
        local widths, total, tallest = {}, 0, 1
        for index, group in ipairs(overview.champion) do
            local title = group.pageTitle
            local width = TextWidth(title, title:GetText() or "")
            local shown = 0
            for _, row in ipairs(group.pageRows) do
                if not row.name:IsControlHidden() then
                    shown = shown + 1
                    width = zo_max(width, page.icon + page.gap + TextWidth(row.name, row.name:GetText() or ""))
                end
            end
            tallest = zo_max(tallest, shown)
            widths[index] = zo_min(zo_ceil(width) + 4, PAGE_COLUMN_W)
            total = total + widths[index]
        end
        local spaceBetween = PAGE_COLUMN_GAP + 30
        total = total + spaceBetween * zo_max(0, #widths - 1)
        local bodyH = overview.bodyH or BODY_H
        local blockH = page.titleH + 8 + tallest * page.rowH
        local top = zo_max(PAGE_TOP, (bodyH - blockH) / 2)
        local x = zo_max(SIDE_MARGIN, (MAIN_W - total) / 2)
        for index, group in ipairs(overview.champion) do
            local columnW = widths[index]
            local title = group.pageTitle
            title:ClearAnchors()
            title:SetDimensions(columnW, page.titleH)
            title:SetAnchor(TOPLEFT, pageView, TOPLEFT, x, top)
            for i, row in ipairs(group.pageRows) do
                local rowTop = top + page.titleH + 8 + (i - 1) * page.rowH
                row.icon:ClearAnchors()
                row.icon:SetAnchor(TOPLEFT, pageView, TOPLEFT, x, rowTop + (page.rowH - page.icon) / 2)
                row.name:ClearAnchors()
                row.name:SetDimensions(columnW - page.icon - page.gap, page.rowH)
                row.name:SetAnchor(TOPLEFT, pageView, TOPLEFT, x + page.icon + page.gap, rowTop)
            end
            x = x + columnW + spaceBetween
        end
    end
end

--------------------------------------------------
-- Overview Tooltips
--------------------------------------------------
local function SetupOverviewNavigation()
    local EMPTY_TITLE  = "Empty"
    local EMPTY_SLOT   = "Nothing is slotted here."
    local EMPTY_GEAR   = "Nothing is equipped in this slot."
    local CLEAN_MUNDUS = "Your mundus stone can't be removed by addons, so you'll need to change it yourself."
    local NO_MUNDUS    = "This build doesn't have a mundus stone."

    local function Layout(tip, name, ...)
        local fn = tip[name] or ZO_Tooltip[name]
        return fn(tip, ...)
    end

    local function TitleTip(tip, title, text)
        Layout(tip, "LayoutTitleAndDescriptionTooltip", title, text)
    end

    local function SkillTip(tip, entry)
        local abilityId = SlotAbility(entry)
        if not abilityId or abilityId == 0 then
            TitleTip(tip, EMPTY_TITLE, EMPTY_SLOT)
            return
        end
        local skillData = FindSkill(entry)
        local progression
        if skillData and IsCrafted(skillData) and type(entry.sc) == "table" and (entry.sc[1] or 0) ~= 0 then
            CraftedTip(tip, entry, skillData)
            return
        elseif skillData and IsCrafted(skillData) then
            progression = skillData:GetPointAllocatorProgressionData()
        else
            progression = SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(abilityId)
        end
        if progression then
            Layout(tip, "LayoutSkillProgression", progression)
        else
            Layout(tip, "LayoutSimpleAbility", abilityId)
        end
    end

    local function QuickslotTip(tip, entry)
        if not entry or (entry.icon or "") == "" then
            TitleTip(tip, EMPTY_TITLE, EMPTY_SLOT)
        elseif entry.t == ACTION_TYPE_ITEM and entry.link and entry.link ~= "" then
            Layout(tip, "LayoutItem", entry.link)
        elseif entry.t == ACTION_TYPE_COLLECTIBLE and entry.id and entry.id ~= 0 then
            Layout(tip, "LayoutCollectibleFromLink", GetCollectibleLink(entry.id))
        else
            TitleTip(tip, ZO_CachedStrFormat("<<C:1>>", entry.n or ""), nil)
        end
    end

    local function GearTip(tip, slot)
        local gear = overview.build and overview.build.gear or {}
        local item = gear[slot]
        if item and item.link and item.link ~= "" then
            Layout(tip, "LayoutItem", item.link)
        else
            TitleTip(tip, GetString("SI_EQUIPSLOT", slot), EMPTY_GEAR)
        end
    end

    local function LineTip(tip, lineData)
        local header = tip:AcquireSection(tip:GetStyle("bodyHeader"))
        header:AddLine(LineName(lineData), tip:GetStyle("title"))
        tip:AddSection(header)
        Layout(tip, "LayoutSkillLinePreview", lineData, true)
    end

    local function AttributesTip(tip)
        local saved = overview.build and overview.build.attributes or {}
        Layout(tip, "LayoutArmoryBuildAttributes", {
            GetAttributeSpentPoints = function(_, attribute) return saved[attribute] or 0 end,
        })
    end

    local function MundusTip(tip, stone)
        local build = overview.build or {}
        if not stone then
            TitleTip(tip, GetString(SI_STATS_MUNDUS_TITLE), build.clean and CLEAN_MUNDUS or NO_MUNDUS)
            return
        end
        local data = { name = MundusName(stone) }
        local buffs = MundusBuffs()
        for i = 1, #buffs do
            if buffs[i].stone == stone then
                local buffName, _, _, buffSlot = GetUnitBuffInfo("player", buffs[i].buffIndex)
                data.name = buffName
                data.description = GetAbilityEffectDescription(buffSlot)
                data.mundusBuffIndex = buffs[i].buffIndex
                break
            end
        end
        if not data.description then
            data.description = "Visit " .. MundusName(stone) .. " mundus stone to get it."
        end
        Layout(tip, "LayoutMundusTooltip", data)
    end

    local function CraftedTip(tip, entry, skillData)
        local craftedId = skillData:GetCraftedAbilityId()
        local scripts = entry.sc
        Layout(tip, "LayoutCraftedAbilityByIds", craftedId, scripts[1] or 0, scripts[2] or 0, scripts[3] or 0)
        if ResetCraftedAbilityScriptSelectionOverride then ResetCraftedAbilityScriptSelectionOverride() end
    end

    local function MasteryTip(tip, abilityId)
        if not abilityId then
            TitleTip(tip, "Class Mastery", "This build doesn't have any Class Mastery passives.")
            return
        end
        local progression = SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(abilityId)
        if progression then
            Layout(tip, "LayoutSkillProgression", progression)
        else
            Layout(tip, "LayoutSimpleAbility", abilityId)
        end
    end

    local function PassivesTip(tip)
        local button = overview.primaryButton
        TitleTip(tip, "Passives", "Press " .. (button or "A") .. " to view all passives.")
    end

    local function StatTip(tip, stat)
        local stats = overview.build and overview.build.stats or {}
        local name = GetString("SI_DERIVEDSTATS", stat)
        local description = ZO_STAT_TOOLTIP_DESCRIPTIONS and ZO_STAT_TOOLTIP_DESCRIPTIONS[stat]
        local text = description and zo_strformat(GetString(description), stats[stat] or 0) or nil
        TitleTip(tip, name, text)
    end

    local function EffectsTip(tip)
        local effects = overview.build and overview.build.effects or {}
        if #effects == 0 then
            TitleTip(tip, "Active Effects", "No buffs, debuffs or food were active when this build was saved.")
            return
        end
        local lines = {}
        for i, effect in ipairs(effects) do
            local kind = effect.food and "Food" or (effect.debuff and "Debuff" or "Buff")
            local name = ZO_CachedStrFormat("<<C:1>>", effect.name or "")
            if effect.stacks then name = name .. " x" .. effect.stacks end
            local icon = (effect.icon and effect.icon ~= "") and zo_iconFormat(effect.icon, 32, 32) .. " " or ""
            lines[i] = icon .. name .. "  |c" .. NOTE_COLOR .. kind .. "|r"
        end
        TitleTip(tip, "Active Effects", table.concat(lines, "\n"))
    end

    local function NoPassivesTip(tip, group)
        TitleTip(tip, group.name .. " Passives", "This build has no points in passive stars.")
    end

    local function PassiveStarTip(tip, star)
        local skillData = CHAMPION_DATA_MANAGER and CHAMPION_DATA_MANAGER:GetChampionSkillData(star.id)
        if skillData then
            Layout(tip, "LayoutArmoryBuildChampionSkill", skillData)
        else
            TitleTip(tip, ZO_CachedStrFormat(SI_CHAMPION_STAR_NAME, GetChampionSkillName(star.id)), nil)
        end
    end

    local function ChampionTip(tip, slot)
        local champion = overview.build and overview.build.champion or {}
        local skillId = champion.stars and champion.stars[slot]
        local skillData = skillId and skillId ~= 0 and CHAMPION_DATA_MANAGER and CHAMPION_DATA_MANAGER:GetChampionSkillData(skillId)
        if skillData then
            Layout(tip, "LayoutArmoryBuildChampionSkill", skillData)
        else
            TitleTip(tip, EMPTY_TITLE, EMPTY_SLOT)
        end
    end

--------------------------------------------------
-- Overview Navigation
--------------------------------------------------
    local HIGHLIGHT_PAD = 6
    local nav = { items = {}, index = nil }

    local function AddItem(item)
        nav.items[#nav.items + 1] = item
    end

    local function BoxItem(control, tip)
        AddItem({
            ref  = control,
            size = function() return control:GetWidth(), control:GetHeight() end,
            tip  = tip,
        })
    end

    local function RowItem(row, tip)
        local rowH = row.rowH or ROW_H
        local iconSize = row.iconSize or ROW_ICON
        local gap = row.gap or 10
        local item = {
            ref     = row.icon,
            offsetY = -(rowH - iconSize) / 2,
            size    = function()
                local text = row.name:GetText() or ""
                return iconSize + gap + zo_min(TextWidth(row.name, text), row.name:GetWidth()), rowH
            end,
            tip     = tip,
        }
        AddItem(item)
        return item
    end

    local function CollectItems()
        nav.items = {}
        local build = overview.build or {}

        local quickslots = build.quickslots or {}
        local wheel = {}
        for slot, view in pairs(overview.quickslots) do wheel[view.index] = { slot = slot, view = view } end
        for _, entry in ipairs(wheel) do
            local slot = entry.slot
            BoxItem(entry.view.box.control, function(side) QuickslotTip(side, quickslots[slot]) end)
        end

        local first, last = SlotRange()
        for _, category in ipairs(BAR_CATEGORIES) do
            local saved = build.bars and build.bars[category] or {}
            for slot = first, last do
                local view = overview.bars[category].slots[slot]
                BoxItem(view.box.control, function(side) SkillTip(side, saved[slot]) end)
            end
        end

        for _, list in ipairs({ WEAPON_SLOTS, ARMOR_SLOTS, JEWELRY_SLOTS }) do
            for _, slot in ipairs(list) do
                RowItem(overview.gear[slot], function(side) GearTip(side, slot) end)
            end
        end

        local lines = build.lines or {}
        if build.clean then lines = ClassLines() end
        for i = 1, 3 do
            local row = overview.lines[i]
            local lineData = lines[i] and SKILLS_DATA_MANAGER:GetSkillLineDataById(lines[i])
            if lineData and not row.name:IsControlHidden() then
                RowItem(row, function(side) LineTip(side, lineData) end)
            end
        end
        for i, row in ipairs(overview.mastery) do
            if not row.name:IsControlHidden() then
                local abilityId = (overview.masteryList or {})[i]
                RowItem(row, function(tip) MasteryTip(tip, abilityId) end)
            end
        end

        local firstLabel = overview.attributes[ATTRIBUTES[1]]
        AddItem({
            ref  = firstLabel,
            size = function()
                local width = 0
                for _, attribute in ipairs(ATTRIBUTES) do
                    local label = overview.attributes[attribute]
                    width = zo_max(width, TextWidth(label, label:GetText() or ""))
                end
                return width, ROW_H * #ATTRIBUTES
            end,
            tip  = AttributesTip,
        })

        local stones = build.mundus or {}
        for i = 1, 2 do
            local row = overview.mundus[i]
            if not row.name:IsControlHidden() then
                local stone = stones[i]
                RowItem(row, function(side) MundusTip(side, stone) end)
            end
        end

        for _, group in ipairs(overview.champion) do
            local slots = {}
            for slot in pairs(group.rows) do slots[#slots + 1] = slot end
            table.sort(slots)
            for _, slot in ipairs(slots) do
                RowItem(group.rows[slot], function(side) ChampionTip(side, slot) end)
            end
        end

        local function CenterItem(label, tip)
            local text = label:GetText() or ""
            local width = zo_min(TextWidth(label, text), label:GetWidth())
            local item = {
                ref     = label,
                offsetX = (label:GetWidth() - width) / 2,
                size    = function() return width, ROW_H end,
                tip     = tip,
            }
            AddItem(item)
            return item
        end

        local passivesItem = CenterItem(overview.lowerPassives, PassivesTip)
        passivesItem.passives = true
        for _, cell in ipairs(overview.statCells) do
            if not cell.label:IsControlHidden() then
                if cell.effects then
                    CenterItem(cell.label, EffectsTip)
                else
                    local stat = cell.stat
                    CenterItem(cell.label, function(tip) StatTip(tip, stat) end)
                end
            end
        end
    end

    local function ItemRect(item)
        local scale = overview.frame:GetScale() or 1
        local width, height = item.size()
        local left = item.ref:GetLeft() + (item.offsetX or 0) * scale
        local top = item.ref:GetTop() + (item.offsetY or 0) * scale
        return left, top, left + width * scale, top + height * scale
    end

    local function CreateHighlight()
        if overview.highlight then return end
        local box = ME:CreateRoundBox(OVERVIEW_NAME .. "Highlight", overview.body.control, 8)
        box:SetFillColor(0, 0, 0, 0)
        box:SetCorner(10)
        overview.highlight = box
    end

    local function PlaceHighlight(item)
        local box = overview.highlight
        if not (box and item) then return end
        local accent = ZO_ColorDef:New(ME:AccentHex())
        local r, g, b = accent:UnpackRGB()
        box:SetEdgeColor(r, g, b, 1)
        local width, height = item.size()
        local offsetX, offsetY = item.offsetX or 0, item.offsetY or 0
        local control = box.control
        control:ClearAnchors()
        control:SetAnchor(TOPLEFT, item.ref, TOPLEFT, offsetX - HIGHLIGHT_PAD, offsetY - HIGHLIGHT_PAD)
        control:SetAnchor(BOTTOMRIGHT, item.ref, TOPLEFT, offsetX + width + HIGHLIGHT_PAD, offsetY + height + HIGHLIGHT_PAD)
        box:SetHidden(false)
    end

    local function ShowTip(item)
        local info = overview.info
        if not (info and info.tooltip) then return end
        info:ClearLines(true)
        if not item then return end
        local ok = pcall(item.tip, info.tooltip)
        if not ok then info:ClearLines(true) end
        info:ResetToTop()
        zo_callLater(function() info:ResetToTop() end, 1)
    end

    local function Select(index)
        local item = nav.items[index]
        if not item then return end
        nav.index = index
        PlaceHighlight(item)
        ShowTip(item)
        if overview.keybinds and KEYBIND_STRIP then KEYBIND_STRIP:UpdateKeybindButtonGroup(overview.keybinds) end
    end

    local function CollectPassiveItems()
        nav.items = {}
        for _, group in ipairs(overview.champion) do
            for _, row in ipairs(group.pageRows) do
                if not row.name:IsControlHidden() then
                    local star = row.star
                    local item
                    if star then
                        item = RowItem(row, function(tip) PassiveStarTip(tip, star) end)
                    else
                        item = RowItem(row, function(tip) NoPassivesTip(tip, group) end)
                    end
                    item.pageGroup = group
                end
            end
        end
    end

    local function SetView(view)
        local onPage = view == "passives"
        overview.view = view
        overview.barsGroup:SetHidden(onPage)
        overview.wheel:SetHidden(onPage)
        if overview.lower then overview.lower:SetHidden(onPage) end
        for _, column in ipairs(overview.columns) do column.control:SetHidden(onPage) end
        if overview.passiveView then overview.passiveView:SetHidden(not onPage) end
    end

    function overview.SelectedGroup()
        if overview.view == "passives" then return nil end
        local item = nav.items[nav.index]
        return item and item.passives or nil
    end

    function overview.OpenPassives()
        if not overview.SelectedGroup() then return end
        nav.mainIndex = nav.index
        SetView("passives")
        CollectPassiveItems()
        Select(1)
        PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    end

    function overview.ClosePassives()
        SetView("main")
        CollectItems()
        Select(nav.mainIndex or 1)
        PlaySound(SOUNDS.GAMEPAD_MENU_BACK)
    end

    local function Nearest(dx, dy)
        local current = nav.items[nav.index]
        if not current then return nil end
        local cl, ct, cr, cb = ItemRect(current)
        local cx, cy = (cl + cr) / 2, (ct + cb) / 2
        local best, bestScore
        for index, item in ipairs(nav.items) do
            if index ~= nav.index then
                local l, t, r, b = ItemRect(item)
                local along = ((l + r) / 2 - cx) * dx + ((t + b) / 2 - cy) * dy
                local edge, across
                if dx ~= 0 then
                    edge = dx > 0 and (l - cr) or (cl - r)
                    across = zo_max(0, t - cb, ct - b)
                else
                    edge = dy > 0 and (t - cb) or (ct - b)
                    across = zo_max(0, l - cr, cl - r)
                end
                if along > 1 and across <= along then
                    local score = zo_max(0, edge) + across * 2
                    if not bestScore or score < bestScore then
                        best, bestScore = index, score
                    end
                end
            end
        end
        return best
    end

    local function Move(dx, dy)
        local index = Nearest(dx, dy)
        if index then
            Select(index)
            PlaySound(SOUNDS.HOR_LIST_ITEM_SELECTED)
        end
    end

    local stockUpdate = ZO_GamepadFocus and ZO_GamepadFocus.UpdateDirectionalInput

    nav.vertical = {
        UpdateDirectionalInput = stockUpdate,
        MoveNext               = function() Move(0, 1) end,
        MovePrevious           = function() Move(0, -1) end,
    }

    nav.horizontal = {
        UpdateDirectionalInput = stockUpdate,
        MoveNext               = function() Move(1, 0) end,
        MovePrevious           = function() Move(-1, 0) end,
    }

    function overview.OnShown()
        CreateHighlight()
        SetView("main")
        CollectItems()
        if not nav.vertical.movementController then
            nav.vertical.movementController = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_VERTICAL)
            nav.horizontal.movementController = ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL)
        end
        Select(1)
        if not nav.active and stockUpdate then
            DIRECTIONAL_INPUT:Activate(nav.vertical, overview.root)
            DIRECTIONAL_INPUT:Activate(nav.horizontal, overview.root)
            nav.active = true
        end
    end

    function overview.OnHiding()
        if nav.active then
            DIRECTIONAL_INPUT:Deactivate(nav.vertical)
            DIRECTIONAL_INPUT:Deactivate(nav.horizontal)
            nav.active = false
        end
        if overview.info then overview.info:ClearLines(true) end
        if overview.highlight then overview.highlight:SetHidden(true) end
        nav.index = nil
        nav.mainIndex = nil
        SetView("main")
    end
end

SetupOverviewNavigation()

function Builds:ShowOverview(build)
    if type(build) ~= "table" then return end
    CreateOverview()
    FillOverview(build)
    LayoutColumns()
    SCENE_MANAGER:Push(OVERVIEW_SCENE)
end

--------------------------------------------------
-- Menu
--------------------------------------------------
local function IsOff() return not IsOn() end

local function LoadOption(build)
    return {
        type       = "button",
        name       = "Load",
        buttonText = "Load",
        disabled   = IsOff,
        tooltip    = function()
            return "Loads this build. If your champion points need a respec, make sure you have " .. RespecGold()
                .. ". Your mundus stone can't be changed by addons, so you'll get a message if you need to visit a different one.\n\n"
                .. BuildDetails(build)
        end,
        func       = function() Builds:Load(build) end,
    }
end

local function OverviewOption(build)
    return {
        type       = "button",
        name       = "Overview",
        buttonText = "Overview",
        disabled   = IsOff,
        tooltip    = "Shows everything saved in this build.",
        func       = function() Builds:ShowOverview(build) end,
    }
end

local function BuildPage(build)
    if build.clean then
        return {
            type     = "submenu",
            name     = CLEAN_NAME,
            disabled = IsOff,
            tooltip  = function() return BuildDetails(build) end,
            options  = {
                {
                    type       = "button",
                    name       = "Load",
                    buttonText = "Load",
                    disabled   = IsOff,
                    tooltip    = function() return BuildDetails(build) end,
                    func       = function() Builds:Load(build) end,
                },
                OverviewOption(build),
            },
        }
    end
    return {
        type     = "submenu",
        name     = function() return build.name end,
        disabled = IsOff,
        tooltip  = function() return BuildDetails(build) end,
        options  = {
            LoadOption(build),
            {
                type       = "button",
                name       = "Save",
                buttonText = "Save",
                disabled   = IsOff,
                confirm    = function() return "Replace " .. build.name .. " with your current setup?" end,
                tooltip    = "Replaces this build with your current setup. Your stats are saved too, including any buffs, debuffs and food you have, so save out of combat with your usual food on.",
                func       = function() Builds:Overwrite(build) end,
            },
            {
                type     = "editbox",
                name     = "Rename",
                disabled = IsOff,
                tooltip  = "Changes the name of this build.",
                getFunc  = function() return build.name end,
                setFunc  = function(val) Builds:Rename(build, val) end,
            },
            {
                type       = "button",
                name       = "Delete",
                buttonText = "Delete",
                disabled   = IsOff,
                confirm    = function() return "Delete " .. build.name .. "? This can't be undone." end,
                tooltip    = "Deletes this build.",
                func       = function() Builds:Delete(build) end,
            },
            OverviewOption(build),
        },
    }
end

function Builds:PageOptions()
    local options = {
        {
            type    = "toggle",
            name    = "Enabled",
            preset  = "YES_NO",
            default = Builds.charDefaults.buildsEnabled,
            tooltip = "Lets you save and load builds.",
            getFunc = function() return IsOn() end,
            setFunc = function(val)
                CV().buildsEnabled = val
                RefreshPanel()
            end,
        },
        {
            type     = "editbox",
            name     = "Save New Build",
            disabled = IsOff,
            tooltip  = "Saves your current setup as a new build. Your stats are saved too, including any buffs, debuffs and food you have, so save out of combat with your usual food on.",
            getFunc  = function() return "" end,
            setFunc  = function(val) Builds:SaveNew(val) end,
        },
        { type = "header", name = "Builds" },
    }
    options[#options + 1] = BuildPage(Builds.clean)
    local builds = List()
    for i = 1, #builds do
        options[#options + 1] = BuildPage(builds[i])
    end
    return options
end

function Builds:GetOptions()
    if not self.submenu then
        self.submenu = {
            type    = "submenu",
            name    = "Builds",
            icon    = SUBMENU_ICON,
            tooltip = function()
                return "Saves your skills, bars, attributes, champion points, gear and quickslots as builds you can load again, as many as you want.\n\n"
                    .. ME.SAVED_CHARACTER_TIP
            end,
            options = function() return Builds:PageOptions() end,
        }
    end
    return { self.submenu }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function Builds:Init()
    self.clean = CleanBuild()
    self:SyncRadial()
end

function Builds:OnPlayerActivated()
    self:SyncRadial()
end

function Builds:OnReset()
    local cv = CV()
    if not cv then return end
    for key, value in pairs(self.charDefaults) do cv[key] = value end
end

ME:RegisterFeature(Builds)
