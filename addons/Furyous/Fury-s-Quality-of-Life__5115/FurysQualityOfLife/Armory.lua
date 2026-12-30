-- Fury's Quality of Life - armory style. Idea from Armory Style Manager by @CyberOnEso, @Dekakaruk and
-- loosej (credited in the README and ESOUI page). Our own code.

local QOL = FurysQualityOfLife
QOL.armoryInner = {}   -- what the Armory style files share
local I = QOL.armoryInner

-- Armory style lives here, in Quality of Life, and nowhere else. Fury's Armory Toolset had its own
-- copy for a few days and has none now.
function QOL.ArmoryMoved()
    local fa = FurysArmory
    return fa ~= nil and fa.RefreshStyle ~= nil and fa.SV ~= nil and fa.SV() ~= nil and fa.IsOn ~= nil and fa.IsOn()
end

-- Fury's Armory Toolset keeps a look with each of its variations ("Save and put back my look").
-- While that is on it puts the look back after every load, so "Save my look" here stays out of
-- its way: two addons using collectibles at the same moment undo each other.
function QOL.ArmoryLooksElsewhere()
    local fa = FurysArmory
    -- its saved settings are not there yet while this addon loads first: then nothing is on
    return fa ~= nil and fa.LookOn ~= nil and fa.SV ~= nil and fa.SV() ~= nil and fa.LookOn() == true
end

local OFF = {}
local function S()
    if QOL.ArmoryMoved() then return OFF end
    return QOL.SV()
end

-- "Save my look" is on and nothing else looks after the look
local function LookWanted()
    return S().armoryStyle == true and not QOL.ArmoryLooksElsewhere()
end
local PLAYER = GAMEPLAY_ACTOR_CATEGORY_PLAYER

-- The kinds of collectibles saved: { game constant name, words }.
local KIND_NAMES = {
    { "COSTUME", GetString(SI_FURYSQUALITYOFLIFE_COSTUME) }, { "HAT", GetString(SI_FURYSQUALITYOFLIFE_HAT) },
        { "HAIR", GetString(SI_FURYSQUALITYOFLIFE_HAIR) }, { "SKIN", GetString(SI_FURYSQUALITYOFLIFE_SKIN) },
    { "POLYMORPH", GetString(SI_FURYSQUALITYOFLIFE_POLYMORPH) }, { "HEAD_MARKING", GetString(SI_LIBFURY_W_HEAD_MARKINGS) },
        { "BODY_MARKING", GetString(SI_LIBFURY_W_BODY_MARKINGS) },
    { "FACIAL_HAIR_HORNS", GetString(SI_LIBFURY_W_FACIAL_HAIR_OR_HORNS) },
        { "FACIAL_ACCESSORY", GetString(SI_FURYSQUALITYOFLIFE_MAJOR_ADORNMENT) },
    { "PIERCING_JEWELRY", GetString(SI_FURYSQUALITYOFLIFE_MINOR_ADORNMENT) },
        { "PERSONALITY", GetString(SI_FURYSQUALITYOFLIFE_PERSONALITY) },
    { "MOUNT", GetString(SI_FURYSQUALITYOFLIFE_MOUNT) }, { "VANITY_PET", GetString(SI_FURYSQUALITYOFLIFE_PET) },
}
local KINDS = {}
for _, kind in ipairs(KIND_NAMES) do
    local value = _G["COLLECTIBLE_CATEGORY_TYPE_" .. kind[1]]
    if value then KINDS[#KINDS + 1] = { type = value, words = kind[2] } end
end

local function Store()
    local sv = S()
    local char = GetCurrentCharacterId()
    sv.armory = sv.armory or {}
    sv.armory[char] = sv.armory[char] or {}
    return sv.armory[char]
end

local TitleName = LibFury.Look.Title

-- Saving
-- The skill styles on the skills slotted on both bars: { [progressionId] = style collectible
-- id, 0 when the skill has no style on }.
local function SkillStyles()
    local styles = {}
    for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for slot = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1, ACTION_BAR_ULTIMATE_SLOT_INDEX + 1 do
            local skillType, lineIndex, skillIndex
            if IsSlotUsed(slot, bar) and GetSlotType(slot, bar) == ACTION_TYPE_ABILITY then
                skillType, lineIndex, skillIndex = GetSpecificSkillAbilityKeysByAbilityId(GetSlotBoundId(slot, bar))
            end
            local skillData = skillType and SKILLS_DATA_MANAGER:GetSkillDataByIndices(skillType, lineIndex, skillIndex)
            local progressionId = skillData and skillData.progressionId
            if progressionId and GetNumProgressionSkillAbilityFxOverrides(progressionId) > 0 then
                styles[progressionId] = GetActiveProgressionSkillAbilityFxOverrideCollectibleId(progressionId)
            end
        end
    end
    return styles
end

local function Snapshot(buildIndex)
    local sv = S()
    local look = { collectibles = {}, randomMount = GetRandomMountType(PLAYER) }
    for _, kind in ipairs(KINDS) do
        look.collectibles[kind.type] = GetActiveCollectibleByType(kind.type, PLAYER)
    end
    local kept = nil
    for _, kindType in ipairs({ COLLECTIBLE_CATEGORY_TYPE_VANITY_PET, COLLECTIBLE_CATEGORY_TYPE_MOUNT }) do
        if look.collectibles[kindType] == 0 then
            local id = LibFury.Look.ActiveHidden(kindType)
            if id ~= 0 then
                look.collectibles[kindType] = id
                kept = kept or {}
                kept[#kept + 1] = ZO_CachedStrFormat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(id))
            end
        end
    end
    if sv.armoryTitle then look.title = TitleName() end
    if sv.armoryRole then look.role = GetSelectedLFGRole() end
    if sv.armorySkillStyles then look.styles = SkillStyles() end
    return look, kept
end

local function BuildName(buildIndex)
    local name = GetArmoryBuildName(buildIndex)
    if name == nil or name == "" then
        return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_BUILD_N), tostring(buildIndex))
    end
    return name
end

-- Current build (armory screen, keyboard)
local loadedLabel
-- I.RefreshEntries: the armory screen parts (defined further down)

local function Remember(buildIndex)
    local sv = S()
    sv.armoryLastLoaded = sv.armoryLastLoaded or {}
    sv.armoryLastLoaded[GetCurrentCharacterId()] = buildIndex
end

-- True when what you have on now is exactly this build: every skill on both bars and every
-- piece of gear (the very same items, in the same slots). Champion points aren't compared.
local MATCH_SLOTS = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}

-- The same skill? A scribed skill can be given as its scribing id on one side and as its
-- ability id on the other, so both ways are tried.
local function SameSkill(a, b)
    if a == b then return true end
    if a ~= 0 and GetAbilityIdForCraftedAbilityId(a) == b then return true end
    if b ~= 0 and GetAbilityIdForCraftedAbilityId(b) == a then return true end
    -- Some skills report another id while they change form (the Arcanist's Fatecarver with Crux up):
    -- the build has one id, the bar another, same skill and morph. The same skill data (skill + morph)
    -- or the very same skill name counts as the same skill.
    if a == 0 or b == 0 then return false end
    local pa = SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(a)
    if pa and pa == SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(b) then return true end
    local name = GetAbilityName(a)
    return name ~= nil and name ~= "" and name == GetAbilityName(b)
end

-- The two ring slots count as one pair: the same two rings swapped still match.
local OTHER_RING = { [EQUIP_SLOT_RING1] = EQUIP_SLOT_RING2, [EQUIP_SLOT_RING2] = EQUIP_SLOT_RING1 }

local function SkillWords(abilityId)
    if abilityId == 0 then return "empty" end
    local name = GetAbilityName(abilityId)
    if name == nil or name == "" then name = GetAbilityName(GetAbilityIdForCraftedAbilityId(abilityId)) end
    return ZO_CachedStrFormat(SI_ABILITY_NAME, name)
end

-- Returns true when you have this build on, or false and what differs.
local function IsWearing(buildIndex)
    for barNumber, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for slot = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1, ACTION_BAR_ULTIMATE_SLOT_INDEX + 1 do
            local saved = GetArmoryBuildSlotBoundId(buildIndex, slot, bar)
            local now = GetSlotBoundId(slot, bar)
            if not SameSkill(saved, now) then
                local barWords = barNumber == 1 and "front" or "back"
                local isUltimate = slot == ACTION_BAR_ULTIMATE_SLOT_INDEX + 1
                local where = isUltimate and barWords .. " bar ultimate" or barWords .. " bar, slot "
                    .. (slot - ACTION_BAR_FIRST_NORMAL_SLOT_INDEX)
                return false, where .. ": the build has " .. SkillWords(saved) .. ", you have " .. SkillWords(now)
            end
        end
    end
    for _, equipSlot in ipairs(MATCH_SLOTS) do
        local state, bagId, slotIndex = GetArmoryBuildEquipSlotInfo(buildIndex, equipSlot)
        local slotWords = zo_strlower(GetString("SI_EQUIPSLOT", equipSlot))
        if state == ARMORY_BUILD_EQUIP_SLOT_STATE_VALID then
            if bagId ~= BAG_WORN then
                return false, slotWords .. ": the build's piece is not worn (it is in a bag)"
            elseif slotIndex ~= equipSlot and slotIndex ~= OTHER_RING[equipSlot] then
                return false, slotWords .. ": the build's piece is worn in another slot"
            end
        elseif state == ARMORY_BUILD_EQUIP_SLOT_STATE_EMPTY then
            if HasItemInSlot(BAG_WORN, equipSlot) then
                return false, slotWords .. ": empty in the build, you wear something there"
            end
        else
            return false, slotWords .. ": the build's piece is missing or out of reach"
        end
    end
    return true
end

-- /qol armorycheck: for each build, whether it matches what you have on and, if not, the
-- first thing that differs. Answers "why does it say UNK?".
function QOL.ArmoryCheck()
    local numBuilds = GetNumUnlockedArmoryBuilds()
    if numBuilds == 0 then
        QOL.Msg("This character has no armory builds.")
        return
    end
    for buildIndex = 1, numBuilds do
        local ok, why = IsWearing(buildIndex)
        if ok then
            QOL.Msg(BuildName(buildIndex) .. ": matches what you have on.")
        else
            QOL.Msg(BuildName(buildIndex) .. ": " .. why .. ".")
        end
    end
end

-- The build you have on now, or nil when none matches (shown as UNK). When two builds
-- hold the very same things, the one you last loaded or saved wins.
local function CurrentBuild()
    local sv = S()
    local last = sv.armoryLastLoaded and sv.armoryLastLoaded[GetCurrentCharacterId()]
    local numBuilds = GetNumUnlockedArmoryBuilds()
    if last and last <= numBuilds and IsWearing(last) then return last end
    for buildIndex = 1, numBuilds do
        if IsWearing(buildIndex) then return buildIndex end
    end
    return nil
end

local function RefreshLoaded()
    if not loadedLabel then return end
    local sv = S()
    if not sv.armoryLoaded then
        loadedLabel:SetHidden(true)
        return
    end
    local buildIndex = CurrentBuild()
    local text
    if buildIndex then
        local icon = ZO_ARMORY_MANAGER:GetBuildIcon(GetArmoryBuildIconIndex(buildIndex))
        text = string.format(GetString(SI_FURYSQUALITYOFLIFE_CURRENT_BUILD_ICON_NAME), zo_iconFormat(icon, 24, 24), BuildName(buildIndex))
    else
        text = GetString(SI_LIBFURY_W_CURRENT_BUILD_UNK)
    end
    loadedLabel:SetText(text)
    loadedLabel:SetHidden(false)
end

-- Made the first time the armory screen opens. If a game update renames the window, the
-- label is simply not added: the armory itself keeps working.
local function MakeLoaded()
    local window = ZO_Armory_Keyboard_TopLevel
    if loadedLabel or not window then return end
    local divider = window:GetNamedChild("Divider")
    loadedLabel = WINDOW_MANAGER:CreateControl("FurysQualityOfLife_ArmoryLoaded", window, CT_LABEL)
    loadedLabel:SetFont(QOL.Theme.Font(LibFury.FONT_20_THICK))
    loadedLabel:SetColor(QOL.Theme.GOOD:UnpackRGBA())
    if divider then
        loadedLabel:SetAnchor(TOPLEFT, divider, BOTTOMLEFT, 0, 2)
    else
        loadedLabel:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 38)
    end
    loadedLabel:SetMouseEnabled(true)
    QOL.Theme.Tip(loadedLabel, GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_THE))
end

-- A save or load changes what the list is sorted by: the game's refresh, our hook sorts.
local function SortAgain()
    if S().armorySort and ARMORY_KEYBOARD_FRAGMENT:IsShowing() then ARMORY_KEYBOARD:RefreshBuilds() end
end

-- When each build was first saved, last saved and last loaded on this character, and the
-- group role it was saved with (for sorting). The game keeps no dates for builds, so these
-- start the first time a build is saved or loaded with Sort on.
local function Stamp(buildIndex, saved)
    local sv = S()
    if not sv.armorySort and not sv.armoryNames then return end
    local char = GetCurrentCharacterId()
    sv.armoryTimes = sv.armoryTimes or {}
    sv.armoryTimes[char] = sv.armoryTimes[char] or {}
    local t = sv.armoryTimes[char][buildIndex] or {}
    sv.armoryTimes[char][buildIndex] = t
    local now = GetTimeStamp()
    if saved then
        t.first = t.first or now
        t.saved = now
        t.role = GetSelectedLFGRole()
    else
        t.loaded = now
    end
end

local function OnSaved(_, result, buildIndex)
    if result ~= ARMORY_BUILD_SAVE_RESULT_SUCCESS then return end
    Stamp(buildIndex, true)
    SortAgain()
    Remember(buildIndex)
    RefreshLoaded()
    if not LookWanted() then return end
    local look, kept = Snapshot(buildIndex)
    Store()[buildIndex] = look
    I.RefreshEntries()
    local n = 0
    for _, id in pairs(look.collectibles) do
        if id ~= 0 then n = n + 1 end
    end
    local styles = ""
    if look.styles then
        local k = 0
        for _, id in pairs(look.styles) do
            if id ~= 0 then k = k + 1 end
        end
        styles = k == 1 and GetString(SI_FURYSQUALITYOFLIFE_SAVED_1_SKILL_STYLE)
            or string.format(GetString(SI_FURYSQUALITYOFLIFE_SAVED_N_SKILL_STYLES), k)
    end
    QOL.Msg(string.format(GetString(SI_FURYSQUALITYOFLIFE_SAVED_YOUR_LOOK_WITH_COLLECTIBLES), BuildName(buildIndex), n,
        look.title
            and (look.title ~= "" and (string.format(GetString(SI_FURYSQUALITYOFLIFE_SAVED_TITLE_NAME), look.title))
                or GetString(SI_FURYSQUALITYOFLIFE_NO_TITLE))
            or "",
        look.role and (GetString(SI_LIBFURY_W_GROUP_ROLE_2)) or "", styles), "armory", "minor")
    if kept then
        QOL.Msg(string.format(GetString(SI_FURYSQUALITYOFLIFE_THE_GAME_HIDES_HERE_BUT_IT),
            table.concat(kept, GetString(SI_LIST_AND_SEPARATOR))), "armory", "minor")
    end
end

I.S, I.LookWanted, I.KINDS, I.Store, I.BuildName, I.Remember = S, LookWanted, KINDS, Store, BuildName, Remember
I.RefreshLoaded, I.MakeLoaded, I.SortAgain, I.Stamp, I.OnSaved = RefreshLoaded, MakeLoaded, SortAgain, Stamp, OnSaved
