-- Build Swap Wheel: shared helpers and saving builds.
-- Nothing here runs on a timer while you play; work happens only when you save or swap.
BuildSwapWheel = {}
local BSW = BuildSwapWheel

BSW.name = "BuildSwapWheel"
BSW.version = "0.1.9"
BSW.MAX_BUILDS = 8
BSW.MAX_NAME = 20

local DEFAULTS = {
    builds = {},      -- [slot] = build
    companions = {},  -- [companionId] = { [slot] = build }
    foodBuffs = {},   -- [food itemId] = buff abilityId, learned the first time each food is eaten
    openFirst = false,
    gear = true,
    skills = true,
    lines = true,
    championStars = false,   -- off until the player has seen it work: champion points were once refunded after a switch
    championRespec = false,  -- costs gold, so only if the player turns it on
    mundus = true,
    quickslots = true,
    food = true,
}

BSW.PLAYER_GEAR = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}
BSW.COMPANION_GEAR = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND,
}
BSW.POISON_SLOTS = { EQUIP_SLOT_POISON, EQUIP_SLOT_BACKUP_POISON }

function BSW.Say(text, isProblem)
    -- "<<1>>" keeps item and build names from being read as format codes
    ZO_Alert(isProblem and UI_ALERT_CATEGORY_ERROR or UI_ALERT_CATEGORY_ALERT, nil, "<<1>>", text)
end

function BSW.ItemUid(bag, slot)
    local id = GetItemUniqueId(bag, slot)
    return id and Id64ToString(id) or nil
end

-- The part of an item link that says what the item is, without display style or name.
function BSW.LinkKey(link)
    if not link or link == "" then return nil end
    return link:match("|H%d:(.-)|h") or link
end

function BSW.CompanionId()
    if HasActiveCompanion() then return GetActiveCompanionDefId() end
end

-- The table of saved builds for "player" or for the companion that is out now (nil if none is out).
function BSW.GetList(kind, create)
    if kind == "player" then return BSW.sv.builds end
    local id = BSW.CompanionId()
    if not id then return nil end
    if create and not BSW.sv.companions[id] then BSW.sv.companions[id] = {} end
    return BSW.sv.companions[id]
end

function BSW.GetBuild(kind, slot)
    local list = BSW.GetList(kind)
    return list and list[slot]
end

local function SaveGear(bag, slots)
    local gear, icon = {}, nil
    for _, slot in ipairs(slots) do
        local uid = BSW.ItemUid(bag, slot)
        if uid then
            gear[slot] = { id = uid, name = zo_strformat("<<t:1>>", GetItemName(bag, slot)) }
            if slot == EQUIP_SLOT_MAIN_HAND or (slot == EQUIP_SLOT_CHEST and not icon) then
                icon = (GetItemInfo(bag, slot))
            end
        end
    end
    return gear, icon
end

local function SaveBar(category)
    local bar = {}
    local hotbar = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(category)
    local first, last = GetAssignableAbilityBarStartAndEndSlots()
    for slot = first, last do
        local action = hotbar:GetSlotData(slot)
        if not action or action:IsEmpty() then
            bar[slot] = { id = 0 }
        elseif action:GetPlayerSkillData() or action:GetCompanionSkillData() then
            bar[slot] = { id = action:GetActionId(), scribed = action:GetActionType() == ACTION_TYPE_CRAFTED_ABILITY }
        end
        -- Anything else was put there by an item (such as a mythic), so it is left out and never touched.
    end
    return bar
end

-- The points spent in one line: [index] = morph or rank
local function ReadPoints(line)
    local skills = {}
    for index = 1, line:GetNumSkills() do
        local skill = line:GetSkillDataByIndex(index)
        if skill:IsPurchased() and not skill:IsCraftedAbility() then
            skills[index] = skill:GetCurrentSkillProgressionKey()
        end
    end
    return skills
end

-- The active class skill lines and their points: [lineId] = { name, skills }
local function SaveClassLines()
    local lines = {}
    for i = 1, SKILLS_DATA_MANAGER:GetNumActiveClassSkillLines() do
        local line = SKILLS_DATA_MANAGER:GetActiveClassSkillLine(i)
        lines[line:GetId()] = { name = BSW.LineName(line), skills = ReadPoints(line) }
    end
    return lines
end

-- Every other line a build may spend points in: weapon, armor, guild, world, war and racial, but not crafting.
function BSW.OtherLines()
    local lines = {}
    for _, skillType in SKILLS_DATA_MANAGER:SkillTypeIterator() do
        local id = skillType:GetSkillType()
        if id ~= SKILL_TYPE_CLASS and id ~= SKILL_TYPE_TRADESKILL then
            for _, line in skillType:SkillLineIterator() do
                if line:IsAvailable() then lines[#lines + 1] = line end
            end
        end
    end
    return lines
end

local function SaveOtherPoints()
    local saved = {}
    for _, line in ipairs(BSW.OtherLines()) do saved[line:GetId()] = ReadPoints(line) end
    return saved
end

local function HasClassMasteryPoints()
    for i = 1, SKILLS_DATA_MANAGER:GetNumActiveClassMasterySkillLines() do
        if SKILLS_DATA_MANAGER:GetActiveClassMasterySkillLine(i):GetNumPointsAllocated() > 0 then return true end
    end
    return false
end

function BSW.LineName(line) return zo_strformat("<<1>>", line:GetName()) end

-- Points spent in all champion trees together. Only read, to notice if a switch ever changes it.
function BSW.SpentChampionPoints()
    local spent = 0
    for i = 1, GetNumChampionDisciplines() do
        spent = spent + GetNumSpentChampionPoints(GetChampionDisciplineId(i))
    end
    return spent
end

-- The points in every champion star that has any: [starId] = points
function BSW.ReadChampionPoints()
    local points = {}
    for tree = 1, GetNumChampionDisciplines() do
        for index = 1, GetNumChampionDisciplineSkills(tree) do
            local star = GetChampionSkillId(tree, index)
            local spent = GetNumPointsSpentOnChampionSkill(star)
            if spent > 0 then points[star] = spent end
        end
    end
    return points
end

-- The names of the mundus stones in effect, as one text ("" if there is none).
function BSW.ReadMundus()
    local names = {}
    for _, index in ipairs({ GetUnitActiveMundusStoneBuffIndices("player") }) do
        local abilityId = select(11, GetUnitBuffInfo("player", index))
        names[#names + 1] = GetString("SI_MUNDUSSTONE", GetAbilityMundusStoneType(abilityId))
    end
    table.sort(names)
    return table.concat(names, " and ")
end

function BSW.ReadChampionBar()
    local stars = {}
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    for slot = first, last do
        stars[slot] = GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION)
    end
    return stars
end

function BSW.ReadQuickslot(slot)
    local category = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
    local slotType = GetSlotType(slot, category)
    local entry = { type = slotType, id = GetSlotBoundId(slot, category) }
    if slotType == ACTION_TYPE_ITEM then
        local link = GetSlotItemLink(slot, category)
        entry.id = GetItemLinkItemId(link)
        entry.key = BSW.LinkKey(link)
        entry.name = zo_strformat("<<t:1>>", GetSlotName(slot, category))
    end
    return entry
end

function BSW.Save(kind, slot)
    local list = BSW.GetList(kind, true)
    if not list then
        BSW.Say("Summon a companion first", true)
        return false
    end
    if BSW.IsBusy() then
        BSW.Say("Still swapping. Save again in a moment.", true)
        return false
    end

    if kind == "player" and SKILLS_AND_ACTION_BAR_MANAGER:DoesSkillPointAllocationModeBatchSave() then
        BSW.Say("Finish your respec first, then save", true)
        return false
    end

    if kind == "player" and BSW.StarsPending() then
        BSW.Say("Champion stars are still changing. Save again in a moment.", true)
        return false
    end

    local old = list[slot]
    local build = { name = old and old.name or ("Build " .. slot) }
    if kind == "player" then
        build.gear, build.icon = SaveGear(BAG_WORN, BSW.PLAYER_GEAR)
        build.poisons = {}
        for _, poisonSlot in ipairs(BSW.POISON_SLOTS) do
            build.poisons[poisonSlot] = BSW.LinkKey(GetItemLink(BAG_WORN, poisonSlot))
        end
        build.bars = {
            [HOTBAR_CATEGORY_PRIMARY] = SaveBar(HOTBAR_CATEGORY_PRIMARY),
            [HOTBAR_CATEGORY_BACKUP] = SaveBar(HOTBAR_CATEGORY_BACKUP),
        }
        build.lines = SaveClassLines()
        build.points = SaveOtherPoints()
        build.mastery = HasClassMasteryPoints()
        build.stars = BSW.ReadChampionBar()
        build.champion = BSW.ReadChampionPoints()
        build.mundus = BSW.ReadMundus()
        build.quickslots = {}
        for i = 1, ACTION_BAR_UTILITY_BAR_SIZE do
            build.quickslots[i] = BSW.ReadQuickslot(i)
        end
        build.currentQuickslot = GetCurrentQuickslot()
        build.food = old and old.food
    else
        build.gear, build.icon = SaveGear(BAG_COMPANION_WORN, BSW.COMPANION_GEAR)
        build.bars = { [HOTBAR_CATEGORY_COMPANION] = SaveBar(HOTBAR_CATEGORY_COMPANION) }
        build.companionId = BSW.CompanionId()
    end
    list[slot] = build
    BSW.Say(build.name .. " saved")
    return true
end

function BSW.Delete(kind, slot)
    local list = BSW.GetList(kind)
    if list then list[slot] = nil end
end

local function OnLoaded(_, addonName)
    if addonName ~= BSW.name then return end
    EVENT_MANAGER:UnregisterForEvent(BSW.name, EVENT_ADD_ON_LOADED)
    BSW.sv = ZO_SavedVars:NewCharacterIdSettings("BuildSwapWheelSV", 1, nil, DEFAULTS)
    BSW.InitSwap()
    BSW.InitWheel()
    BSW.InitSettings()
end
EVENT_MANAGER:RegisterForEvent(BSW.name, EVENT_ADD_ON_LOADED, OnLoaded)
