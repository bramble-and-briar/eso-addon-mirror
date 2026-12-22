-- Fury's Armory Toolset: Armory style (moved here from Fury's Quality of Life, 2026.12.16.10).
-- Idea from Armory Style Manager by @CyberOnEso, @Dekakaruk and loosej (credited on the ESOUI
-- page and README only). Our own code, the same code Quality of Life used, tested there.
--
-- The game's Armory saves your gear, skills, champion points and outfit, but not the rest of
-- your look. With this on, saving an armory build also saves (for this character) what you have
-- out: costume, hat, hair, skin, polymorph, markings, jewelry, personality, mount (and random
-- mount), non-combat pet, and with their own switches your title, group finder role and the
-- skill styles on the skills slotted on both bars.
-- Loading that build puts them back one at a time: each waits until the game confirms it, and
-- nothing is changed while you are in combat. A pet or mount you can't use where you are (a
-- house, Cyrodiil) goes back when you next arrive where you can. A build saved where the game
-- hides your pet still keeps that pet.
-- With their own switches, the armory screen (keyboard) shows "Current build", icons of what the
-- open build keeps, a lock so it can't be saved over, a sort order and "Suggest a name".
-- Everything here only runs while Fury's Armory Toolset is on and the switch for it is on.
-- Saved in FurysArmory_SV.style with the same field names Quality of Life used (armoryStyle,
-- armory[charId][buildIndex], armoryLocks, armoryTimes, armoryLastLoaded...), so the import
-- from Quality of Life (A.ImportStyle, bottom of this file) is a plain copy.

local A = FurysArmory

-- The settings and saved looks. While Fury's Armory Toolset is off this answers an empty table, so
-- every switch reads as off and nothing is written.
local OFF = {}
local function S()
    if not A.IsOn() then return OFF end
    return A.StyleSV()
end

function A.StyleSV()
    local sv = A.SV()
    sv.style = sv.style or {}
    return sv.style
end

local EVENT_NAME = A.name .. "Armory"
local STEP = A.name .. "ArmoryStep"
local PLAYER = GAMEPLAY_ACTOR_CATEGORY_PLAYER
local WAIT_MS = 3000       -- how long one collectible may take to confirm
local GAP_MS = 250         -- pause between two collectibles

-- The kinds of collectibles saved: { game constant name, words }.
local KIND_NAMES = {
    { "COSTUME", GetString(FURYSARMORY_KIND_COSTUME) }, { "HAT", GetString(FURYSARMORY_KIND_HAT) }, { "HAIR", GetString(FURYSARMORY_KIND_HAIR) }, { "SKIN", GetString(FURYSARMORY_KIND_SKIN) },
    { "POLYMORPH", GetString(FURYSARMORY_KIND_POLYMORPH) }, { "HEAD_MARKING", GetString(LIBFURY_W_HEAD_MARKINGS) }, { "BODY_MARKING", GetString(LIBFURY_W_BODY_MARKINGS) },
    { "FACIAL_HAIR_HORNS", GetString(LIBFURY_W_FACIAL_HAIR_OR_HORNS) }, { "FACIAL_ACCESSORY", GetString(FURYSARMORY_MAJOR_ADORNMENT) },
    { "PIERCING_JEWELRY", GetString(FURYSARMORY_MINOR_ADORNMENT) }, { "PERSONALITY", GetString(FURYSARMORY_KIND_PERSONALITY) },
    { "MOUNT", GetString(FURYSARMORY_KIND_MOUNT) }, { "VANITY_PET", GetString(FURYSARMORY_KIND_PET) },
}
local KINDS = {}
for _, kind in ipairs(KIND_NAMES) do
    local value = _G["COLLECTIBLE_CATEGORY_TYPE_" .. kind[1]]
    if value then KINDS[#KINDS + 1] = { type = value, words = kind[2] } end
end

local queue = {}       -- { type, id } still to put back
local pending = {}     -- type -> id that couldn't be used here (put back on the next zone)
local current = nil    -- the step waiting for its confirmation
local putBack = 0
local wantRandom = nil -- random mount setting to put back once the queue is done

local function Store()
    local sv = S()
    local char = GetCurrentCharacterId()
    sv.armory = sv.armory or {}
    sv.armory[char] = sv.armory[char] or {}
    return sv.armory[char]
end

local function TitleName()
    local index = GetCurrentTitleIndex()
    if index == nil or index == 0 then return "" end
    return GetTitle(index)
end

local function SelectTitleByName(name)
    if name == "" then
        SelectTitle(nil)
        return
    end
    for i = 1, GetNumTitles() do
        if GetTitle(i) == name then
            SelectTitle(i)
            return
        end
    end
end

------------------------------------------------------------------------------
-- Saving
------------------------------------------------------------------------------
-- The skill styles on the skills slotted on both bars: { [progressionId] = style collectible
-- id, 0 when the skill has no style on }.
local function SkillStyles()
    local styles = {}
    for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for slot = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1, ACTION_BAR_ULTIMATE_SLOT_INDEX + 1 do
            if IsSlotUsed(slot, bar) and GetSlotType(slot, bar) == ACTION_TYPE_ABILITY then
                local skillType, lineIndex, skillIndex = GetSpecificSkillAbilityKeysByAbilityId(GetSlotBoundId(slot, bar))
                local skillData = skillType and SKILLS_DATA_MANAGER:GetSkillDataByIndices(skillType, lineIndex, skillIndex)
                local progressionId = skillData and skillData.progressionId
                if progressionId and GetNumProgressionSkillAbilityFxOverrides(progressionId) > 0 then
                    styles[progressionId] = GetActiveProgressionSkillAbilityFxOverrideCollectibleId(progressionId)
                end
            end
        end
    end
    return styles
end

-- 2026.12.14.21: in a house (and Cyrodiil/Imperial City) the game hides your non-combat pet,
-- and GetActiveCollectibleByType then answers "no pet". The pet still counts as active: the
-- game's Collections window shows its check mark from IsActive (collectibletile_keyboard.lua).
-- So when the quick read says none, ask each owned pet (or mount) the same way.
local function ActiveHidden(kindType)
    for _, data in ZO_COLLECTIBLE_DATA_MANAGER:CollectibleIterator({ function(d)
        return d:IsCategoryType(kindType) and d:IsUnlocked() and d:IsActive(PLAYER)
    end }) do
        return data:GetId()
    end
    return 0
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
            local id = ActiveHidden(kindType)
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
    if name == nil or name == "" then return zo_strformat(GetString(FURYSARMORY_BUILD_3), tostring(buildIndex)) end
    return name
end

------------------------------------------------------------------------------
-- Current build (armory screen, keyboard)
------------------------------------------------------------------------------
local loadedLabel
local RefreshEntries   -- the armory screen parts (defined further down)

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
    -- 2026.12.14.22: some skills report another id while they change form (the Arcanist's
    -- Fatecarver with Crux up): the build has one id, the bar another, same skill and morph.
    -- The same skill data (skill + morph) or the very same skill name counts as the same skill.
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
                local where = ((barNumber == 1) and zo_strformat(GetString(FURYSARMORY_FRONT_BAR_SLOT), tostring((slot - ACTION_BAR_FIRST_NORMAL_SLOT_INDEX))) or zo_strformat(GetString(FURYSARMORY_BACK_BAR_SLOT), tostring((slot - ACTION_BAR_FIRST_NORMAL_SLOT_INDEX))))
                if slot == ACTION_BAR_ULTIMATE_SLOT_INDEX + 1 then where = ((barNumber == 1) and GetString(FURYSARMORY_FRONT_BAR_ULTIMATE) or GetString(FURYSARMORY_BACK_BAR_ULTIMATE)) end
                return false, zo_strformat(GetString(FURYSARMORY_THE_BUILD_HAS_YOU_HAVE), tostring(where), tostring(SkillWords(saved)), tostring(SkillWords(now)))
            end
        end
    end
    for _, equipSlot in ipairs(MATCH_SLOTS) do
        local state, bagId, slotIndex = GetArmoryBuildEquipSlotInfo(buildIndex, equipSlot)
        local slotWords = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", equipSlot))   -- English lower-cases it in the text (<<z:1>>)
        if state == ARMORY_BUILD_EQUIP_SLOT_STATE_VALID then
            if bagId ~= BAG_WORN then
                return false, zo_strformat(GetString(FURYSARMORY_THE_BUILDS_PIECE_IS_NOT_WORN_IT), tostring(slotWords))
            elseif slotIndex ~= equipSlot and slotIndex ~= OTHER_RING[equipSlot] then
                return false, zo_strformat(GetString(FURYSARMORY_THE_BUILDS_PIECE_IS_WORN_IN_ANOTHER), tostring(slotWords))
            end
        elseif state == ARMORY_BUILD_EQUIP_SLOT_STATE_EMPTY then
            if HasItemInSlot(BAG_WORN, equipSlot) then return false, zo_strformat(GetString(FURYSARMORY_EMPTY_IN_THE_BUILD_YOU_WEAR_SOMETHING), tostring(slotWords)) end
        else
            return false, zo_strformat(GetString(FURYSARMORY_THE_BUILDS_PIECE_IS_MISSING_OR_OUT), tostring(slotWords))
        end
    end
    return true
end

-- /qol armorycheck: for each build, whether it matches what you have on and, if not, the
-- first thing that differs. Answers "why does it say UNK?".
function A.StyleCheck()
    local numBuilds = GetNumUnlockedArmoryBuilds()
    if numBuilds == 0 then
        A.Msg(GetString(FURYSARMORY_THIS_CHARACTER_HAS_NO_ARMORY_BUILDS))
        return
    end
    for buildIndex = 1, numBuilds do
        local ok, why = IsWearing(buildIndex)
        if ok then
            A.Msg(zo_strformat(GetString(FURYSARMORY_MATCHES_WHAT_YOU_HAVE_ON_2), tostring(BuildName(buildIndex))))
        else
            A.Msg(BuildName(buildIndex) .. ": " .. why .. ".")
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
        text = GetString(FURYSARMORY_CURRENT_BUILD) .. zo_iconFormat(icon, 24, 24) .. " " .. BuildName(buildIndex)
    else
        text = GetString(LIBFURY_W_CURRENT_BUILD_UNK)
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
    loadedLabel = WINDOW_MANAGER:CreateControl("FurysArmory_StyleLoaded", window, CT_LABEL)
    loadedLabel:SetFont(A.Theme.Font(LibFury.FONT_20_THICK))
    loadedLabel:SetColor(A.Theme.GOOD:UnpackRGBA())
    if divider then
        loadedLabel:SetAnchor(TOPLEFT, divider, BOTTOMLEFT, 0, 2)
    else
        loadedLabel:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 38)
    end
    loadedLabel:SetMouseEnabled(true)
    A.Theme.Tip(loadedLabel, GetString(FURYSARMORY_FURY_S_ARMORY_TOOLSET_THE_ARMORY))
end

local function OnArmoryShown(_, newState)
    if newState ~= SCENE_FRAGMENT_SHOWING then return end
    MakeLoaded()
    RefreshLoaded()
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
    Remember(buildIndex)
    RefreshLoaded()
    if not S().armoryStyle then return end
    local look, kept = Snapshot(buildIndex)
    Store()[buildIndex] = look
    RefreshEntries()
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
        styles = string.format(GetString(FURYSARMORY_SKILL_STYLE_3), k, k == 1 and "" or GetString(FURYSARMORY_PLURAL_S))
    end
    A.Theme.Chat(string.format(GetString(FURYSARMORY_SAVED_YOUR_LOOK_WITH_COLLECTIBLES), BuildName(buildIndex), n,
        look.title and (look.title ~= "" and (zo_strformat(GetString(FURYSARMORY_TITLE_4), tostring(look.title))) or GetString(FURYSARMORY_NO_TITLE)) or "",
        look.role and (GetString(LIBFURY_W_GROUP_ROLE_2)) or "", styles), "style", "minor")
    if kept then
        A.Theme.Chat(string.format(GetString(FURYSARMORY_THE_GAME_HIDES_HERE_BUT_IT),
            table.concat(kept, GetString(FURYSARMORY_AND))), "style", "minor")
    end
end


------------------------------------------------------------------------------
-- On the armory screen (keyboard): what each build saved, and a lock
-- Idea from Armory Style Manager (icons for the saved look, lock against overwriting).
-- Our own controls are laid over the empty right side of the open build's header; the
-- game's controls are not moved, hidden or replaced.
------------------------------------------------------------------------------
local ICON_SIZE = 30
local ICON_MIN = 22
local ICON_GAP = 4
local LOCK_SIZE = 28
local LOCK_ON = "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_locked32.dds"
local LOCK_OFF = "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_unlocked32.dds"
local RANDOM_MOUNT_ICONS = {
    [RANDOM_MOUNT_TYPE_FAVORITE] = "EsoUI/Art/Collections/Random_FavoriteMount.dds",
    [RANDOM_MOUNT_TYPE_ANY] = "EsoUI/Art/Collections/Random_AnyMount.dds",
}

local parts = {}       -- expanded build entry control -> our controls on it
local partCount = 0

local function Locks()
    local sv = S()
    local char = GetCurrentCharacterId()
    sv.armoryLocks = sv.armoryLocks or {}
    sv.armoryLocks[char] = sv.armoryLocks[char] or {}
    return sv.armoryLocks[char]
end

local function IsLocked(buildIndex)
    if not S().armoryLock or buildIndex == nil then return false end
    return Locks()[buildIndex] == true
end

local function LockedText(buildIndex)
    return zo_strformat(GetString(FURYSARMORY_IS_LOCKED_SO_IT_CANT_BE_SAVED), tostring(BuildName(buildIndex)))
end

-- What one build keeps, as { icon, tip } in the order of KINDS, plus the title text.
local SKILL_STYLES_ICON = "EsoUI/Art/MainMenu/menuBar_skills_up.dds"

local function LookIcons(look)
    local icons = {}
    for _, kind in ipairs(KINDS) do
        local id = look.collectibles[kind.type]
        local random = kind.type == COLLECTIBLE_CATEGORY_TYPE_MOUNT and look.randomMount and RANDOM_MOUNT_ICONS[look.randomMount]
        if id and id ~= 0 and not random then
            local name = ZO_CachedStrFormat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(id))
            icons[#icons + 1] = { icon = GetCollectibleIcon(id), tip = zo_strformat("<<C:1>>: <<2>>", kind.words, name) }
        elseif random then
            icons[#icons + 1] = { icon = RANDOM_MOUNT_ICONS[look.randomMount],
                tip = GetString(FURYSARMORY_MOUNT) .. GetString("SI_RANDOMMOUNTTYPE", look.randomMount) }
        end
    end
    if look.role and ZO_GetKeyboardRoleIcon(look.role) then
        icons[#icons + 1] = { icon = ZO_GetKeyboardRoleIcon(look.role), tip = GetString(FURYSARMORY_GROUP_FINDER_ROLE) .. GetString("SI_LFGROLE", look.role) }
    end
    -- skill styles: one icon (the first style's own icon), its tip lists them all
    if look.styles then
        local names, icon = {}, nil
        local none = 0
        for _, id in pairs(look.styles) do
            if id ~= 0 then
                names[#names + 1] = ZO_CachedStrFormat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(id))
                icon = icon or GetCollectibleIcon(id)
            else
                none = none + 1
            end
        end
        table.sort(names)
        local tip
        if #names > 0 then
            tip = GetString(FURYSARMORY_SKILL_STYLES_2) .. table.concat(names, ", ")
            if none > 0 then tip = tip .. string.format(GetString(FURYSARMORY_OTHER_SKILL_WITHOUT_A_STYLE), none, none == 1 and "" or GetString(FURYSARMORY_PLURAL_S)) end
        else
            tip = GetString(FURYSARMORY_SKILL_STYLES_SAVED_NONE_OF_THE)
        end
        icons[#icons + 1] = { icon = icon or SKILL_STYLES_ICON, tip = tip }
    end
    return icons
end

-- room kept free at the right of the header: the arrow, our lock, and Armory Style Manager's
-- lock and role buttons when that addon is on
local function RightReserve()
    local right = 10 + 16 + 12
    if S().armoryLock then right = right + LOCK_SIZE + 12 end
    if ArmoryStyleManager ~= nil then right = right + 100 end
    return right
end

local function MakeIcon(p)
    partCount = partCount + 1
    local icon = WINDOW_MANAGER:CreateControl("FurysArmory_StyleIcon" .. partCount, p.header, CT_TEXTURE)
    icon:SetMouseEnabled(true)
    icon:SetDrawLayer(DL_OVERLAY)
    icon:SetHandler("OnMouseEnter", function(self) A.Theme.ShowTip(self, self.fqolTip) end)
    icon:SetHandler("OnMouseExit", A.Theme.HideTip)
    p.icons[#p.icons + 1] = icon
    return icon
end

local RefreshEntry

local function MakeParts(control)
    local header = control:GetNamedChild("ContainerHeader")
    local name = header and header:GetNamedChild("Name")
    local collapse = header and header:GetNamedChild("Collapse")
    if not name or not collapse then return nil end
    partCount = partCount + 1
    local p = { header = header, name = name, icons = {} }

    p.lock = WINDOW_MANAGER:CreateControl("FurysArmory_StyleLock" .. partCount, header, CT_BUTTON)
    p.lock:SetDimensions(LOCK_SIZE, LOCK_SIZE)
    p.lock:SetAnchor(RIGHT, collapse, LEFT, -12, 0)
    p.lock:SetDrawLayer(DL_OVERLAY)
    p.lock:SetHandler("OnClicked", function()
        local buildIndex = p.buildIndex
        if not buildIndex then return end
        local locks = Locks()
        if locks[buildIndex] then locks[buildIndex] = nil else locks[buildIndex] = true end
        PlaySound(SOUNDS.DEFAULT_CLICK)
        RefreshEntry(control)
        KEYBIND_STRIP:UpdateKeybindButtonGroup(ARMORY_KEYBOARD.keybindStripDescriptor)
        A.Theme.ShowTip(p.lock, p.lockTip())
    end)
    p.lockTip = function()
        if IsLocked(p.buildIndex) then
            return GetString(FURYSARMORY_FURY_S_ARMORY_TOOLSET_THIS_BUILD)
        end
        return GetString(FURYSARMORY_FURY_S_ARMORY_TOOLSET_LOCK_THIS)
    end
    A.Theme.Tip(p.lock, p.lockTip)

    p.more = WINDOW_MANAGER:CreateControl("FurysArmory_StyleMore" .. partCount, header, CT_LABEL)
    p.more:SetFont(A.Theme.Font(LibFury.FONT_18_THICK))
    p.more:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
    p.more:SetMouseEnabled(true)
    p.more:SetHandler("OnMouseEnter", function(self) A.Theme.ShowTip(self, self.fqolTip) end)
    p.more:SetHandler("OnMouseExit", A.Theme.HideTip)

    p.none = WINDOW_MANAGER:CreateControl("FurysArmory_StyleNone" .. partCount, header, CT_LABEL)
    p.none:SetFont(A.Theme.Font(LibFury.FONT_16))
    p.none:SetColor(ZO_DISABLED_TEXT:UnpackRGBA())
    p.none:SetMouseEnabled(true)
    p.none:SetText(GetString(FURYSARMORY_NO_LOOK_SAVED_YET))
    p.none:SetAnchor(RIGHT, header, RIGHT, -RightReserve(), 0)
    A.Theme.Tip(p.none, GetString(FURYSARMORY_FURY_S_ARMORY_TOOLSET_THIS_BUILD_2))

    parts[control] = p
    return p
end

RefreshEntry = function(control)
    local sv = S()
    local p = parts[control]
    if not p and (sv.armoryShowLook or sv.armoryLock) then p = MakeParts(control) end
    if not p then return end
    local data = control.dataEntry and control.dataEntry.data
    p.buildIndex = data and data:GetBuildIndex()

    -- the lock
    p.lock:SetHidden(not sv.armoryLock or p.buildIndex == nil)
    if sv.armoryLock then
        local locked = IsLocked(p.buildIndex)
        p.lock:SetNormalTexture(locked and LOCK_ON or LOCK_OFF)
        p.lock:SetAlpha(locked and 1 or 0.45)
    end

    -- the saved look
    -- every icon lets go of its old place first: they are laid out against each other, so
    -- an old anchor left in place would make a loop
    for _, icon in ipairs(p.icons) do
        icon:SetHidden(true)
        icon:ClearAnchors()
    end
    p.more:ClearAnchors()
    p.more:SetHidden(true)
    p.none:SetHidden(true)
    if not sv.armoryShowLook or p.buildIndex == nil then return end
    local look = Store()[p.buildIndex]
    p.none:ClearAnchors()
    p.none:SetAnchor(RIGHT, p.header, RIGHT, -RightReserve(), 0)
    if not look then
        p.none:SetText(GetString(FURYSARMORY_NO_LOOK_SAVED_YET))
        p.none:SetHidden(false)
        return
    end
    -- the title isn't drawn (it would crowd the header); it is named in every icon's tip
    local head = GetString(FURYSARMORY_SAVED_WITH_THIS_BUILD)
    if look.title and look.title ~= "" then head = zo_strformat(GetString(FURYSARMORY_SAVED_WITH_THIS_BUILD_TITLE_2), tostring(look.title)) end
    local list = LookIcons(look)
    if #list == 0 then
        p.none:SetText(GetString(FURYSARMORY_LOOK_SAVED_NOTHING_OUT))
        p.none:SetHidden(false)
        return
    end

    -- Laid out from the right, ending left of the lock (or the arrow), so they never run into
    -- the build's name. Armory Style Manager centers the name and adds its own buttons on the
    -- right, so with it on, more room is kept free.
    local headerWidth = p.header:GetWidth()
    if headerWidth == 0 then headerWidth = 600 end
    local asm = ArmoryStyleManager ~= nil
    local textWidth = p.name:GetTextWidth()
    local nameRight
    if asm then nameRight = (headerWidth + textWidth) / 2 else nameRight = 10 + 48 + 15 + textWidth end
    local right = RightReserve()
    local room = headerWidth - nameRight - 20 - right
    local size = ICON_SIZE
    local fit = math.floor((room + ICON_GAP) / (size + ICON_GAP))
    if fit < #list then
        size = ICON_MIN
        fit = math.floor((room + ICON_GAP) / (size + ICON_GAP))
    end
    local shown = #list
    if fit < #list then shown = math.max(fit - 1, 0) end

    local nextTo   -- the control the next icon (going left) sits against
    if shown < #list then
        local rest = {}
        for k = shown + 1, #list do rest[#rest + 1] = list[k].tip end
        p.more:ClearAnchors()
        p.more:SetAnchor(RIGHT, p.header, RIGHT, -right, 0)
        p.more:SetText("+" .. (#list - shown))
        p.more.fqolTip = GetString(FURYSARMORY_ALSO_SAVED_WITH_THIS_BUILD) .. table.concat(rest, "\n")
        p.more:SetHidden(false)
        nextTo = p.more
    end
    -- make any icons still missing first, so icon k is always p.icons[k]
    while #p.icons < shown do MakeIcon(p) end
    for k = shown, 1, -1 do
        local icon = p.icons[k]
        if nextTo then
            icon:SetAnchor(RIGHT, nextTo, LEFT, -ICON_GAP, 0)
        else
            icon:SetAnchor(RIGHT, p.header, RIGHT, -right, 0)
        end
        icon:SetDimensions(size, size)
        icon:SetTexture(list[k].icon)
        icon.fqolTip = head .. "\n" .. list[k].tip
        icon:SetHidden(false)
        nextTo = icon
    end
end

RefreshEntries = function()
    for _, control in ipairs(ARMORY_KEYBOARD.list.activeControls or {}) do
        if control.championBar then RefreshEntry(control) end   -- only the open (expanded) build
    end
end

------------------------------------------------------------------------------
-- Sorting the build list (armory screen, keyboard)
-- Only the order the builds are listed in changes: build numbers, names and what each
-- build holds stay as the game has them.
------------------------------------------------------------------------------
local SORTS = {
    { key = "game",   words = GetString(LIBFURY_W_GAME_ORDER),          tip = GetString(FURYSARMORY_THE_GAME_S_OWN_ORDER_BUILD) },
    { key = "name",   words = GetString(LIBFURY_W_NAME_A_TO_Z),         tip = GetString(FURYSARMORY_BY_THE_BUILD_S_NAME_A) },
    { key = "made",   words = GetString(LIBFURY_W_FIRST_SAVED),         tip = GetString(FURYSARMORY_OLDEST_FIRST_BY_THE_FIRST_TIME) },
    { key = "saved",  words = GetString(LIBFURY_W_LAST_SAVED),          tip = GetString(FURYSARMORY_NEWEST_FIRST_BY_THE_LAST_TIME) },
    { key = "loaded", words = GetString(LIBFURY_W_LAST_LOADED),         tip = GetString(FURYSARMORY_NEWEST_FIRST_BY_THE_LAST_TIME_2) },
    { key = "role",   words = GetString(LIBFURY_W_GROUP_ROLE),          tip = GetString(FURYSARMORY_TANK_THEN_HEALER_THEN_DAMAGE_THE) },
}
local ROLE_ORDER = { [LFG_ROLE_TANK] = 1, [LFG_ROLE_HEAL] = 2, [LFG_ROLE_DPS] = 3 }
local sortLabel

local function SortInfo()
    local key = S().armorySortBy or "game"
    for _, sort in ipairs(SORTS) do
        if sort.key == key then return sort end
    end
    return SORTS[1]
end

local function Times(buildIndex)
    local sv = S()
    local all = sv.armoryTimes and sv.armoryTimes[GetCurrentCharacterId()]
    return (all and all[buildIndex]) or {}
end

-- true when build a goes before build b
local function Before(key, a, b)
    local ia, ib = a:GetBuildIndex(), b:GetBuildIndex()
    if key == "name" or key == "role" then
        if key == "role" then
            local ra = ROLE_ORDER[Times(ia).role or 0] or 9
            local rb = ROLE_ORDER[Times(ib).role or 0] or 9
            if ra ~= rb then return ra < rb end
        end
        local na, nb = zo_strlower(a:GetName() or ""), zo_strlower(b:GetName() or "")
        if na ~= nb then return na < nb end
        return ia < ib
    end
    local field = key == "made" and "first" or key
    local ta, tb = Times(ia)[field], Times(ib)[field]
    if ta and tb and ta ~= tb then
        if key == "made" then return ta < tb end
        return ta > tb
    end
    if ta and not tb then return true end
    if tb and not ta then return false end
    return ia < ib
end

local function SortList(scrollToSelected)
    local sv = S()
    if not sv.armorySort then return end
    local key = SortInfo().key
    if key == "game" then return end
    local list = ARMORY_KEYBOARD.list
    local dataList = ZO_ScrollList_GetDataList(list)
    local builds, others = {}, {}
    for _, entry in ipairs(dataList) do
        local data = entry.data
        if data and data.GetBuildIndex then builds[#builds + 1] = entry else others[#others + 1] = entry end
    end
    table.sort(builds, function(x, y) return Before(key, x.data, y.data) end)
    ZO_ClearNumericallyIndexedTable(dataList)
    local selectedAt
    for _, entry in ipairs(builds) do
        dataList[#dataList + 1] = entry
        if entry.data:GetBuildIndex() == ARMORY_KEYBOARD.selectedBuildIndex then selectedAt = #dataList end
    end
    for _, entry in ipairs(others) do dataList[#dataList + 1] = entry end
    ZO_ScrollList_Commit(list)
    if scrollToSelected and selectedAt then
        ZO_ScrollList_ScrollDataToCenter(list, selectedAt, nil, true)
    end
end

local function RefreshSortLabel()
    if not sortLabel then return end
    sortLabel:SetHidden(not S().armorySort)
    sortLabel:SetText(GetString(FURYSARMORY_SORT) .. SortInfo().words .. "  " .. zo_iconFormat("EsoUI/Art/Buttons/scrollbox_downArrow_up.dds", 16, 16))
end

local function MakeSortLabel()
    local window = ZO_Armory_Keyboard_TopLevel
    if sortLabel or not window then return end
    local divider = window:GetNamedChild("Divider")
    sortLabel = WINDOW_MANAGER:CreateControl("FurysArmory_StyleSort", window, CT_LABEL)
    sortLabel:SetFont(A.Theme.Font(LibFury.FONT_18_THICK))
    sortLabel:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
    if divider then
        sortLabel:SetAnchor(TOPRIGHT, divider, BOTTOMRIGHT, 0, 4)
    else
        sortLabel:SetAnchor(TOPRIGHT, window, TOPRIGHT, -40, 40)
    end
    sortLabel:SetMouseEnabled(true)
    sortLabel:SetHandler("OnMouseUp", function(self, button, upInside)
        if not upInside then return end
        A.Theme.HideTip()
        ClearMenu()
        for _, sort in ipairs(SORTS) do
            AddMenuItem(sort.words, function()
                S().armorySortBy = sort.key
                RefreshSortLabel()
                ARMORY_KEYBOARD:RefreshBuilds(true)
            end)
        end
        ShowMenu(self)
    end)
    A.Theme.Tip(sortLabel, function()
        return GetString(FURYSARMORY_FURY_S_ARMORY_TOOLSET_CLICK_TO) .. SortInfo().words .. ". " .. SortInfo().tip ..
            GetString(FURYSARMORY_ONLY_THE_LIST_ORDER_CHANGES_BUILD)
    end)
end

local function OnBuildsRefreshed(_, scrollToSelected)
    SortList(scrollToSelected)
    RefreshLoaded()
    RefreshEntries()
end

------------------------------------------------------------------------------
-- Name suggestions (the keyboard armory build settings dialog)
-- 2026.12.18.12 (Albert): armory slots hold bases in Fury's Armory Toolset, so the name says which base:
-- "B1 WW Thief", "B2 Vamp Lady". B and a number, the curse (Clean, Vamp, WW), then the mundus
-- without "The". A slot already named B<n> keeps its number; otherwise the lowest number no other
-- slot uses.
------------------------------------------------------------------------------
local CURSE_SHORT = { [CURSE_TYPE_VAMPIRE] = GetString(FURYSARMORY_VAMP), [CURSE_TYPE_WEREWOLF] = "WW" }
local nameLink

local function BaseNumber(buildIndex)
    local own = tonumber(string.match(GetArmoryBuildName(buildIndex) .. " ", "^B(%d+) "))
    if own then return own end
    local used = {}
    for b = 1, GetNumUnlockedArmoryBuilds() do
        if b ~= buildIndex then
            local n = tonumber(string.match(GetArmoryBuildName(b) .. " ", "^B(%d+) "))
            if n then used[n] = true end
        end
    end
    local n = 1
    while used[n] do n = n + 1 end
    return n
end

function A.SuggestBuildName(buildIndex)
    local limit = MAX_ARMORY_BUILD_NAME_LENGTH or 20
    local parts = { "B" .. BaseNumber(buildIndex), CURSE_SHORT[GetArmoryBuildCurseType(buildIndex)] or GetString(FURYSARMORY_CLEAN) }
    local stones = {}
    for _, stone in ipairs({ GetArmoryBuildPrimaryMundusStone(buildIndex), GetArmoryBuildSecondaryMundusStone(buildIndex) }) do
        if stone and stone ~= MUNDUS_STONE_INVALID then
            local name = string.gsub(A.StoneName(stone), "^[Tt]he ", "")
            stones[#stones + 1] = name
        end
    end
    if #stones > 0 then parts[#parts + 1] = table.concat(stones, "/") end
    local text = table.concat(parts, " ")
    if ZoUTF8StringLength(text) > limit then text = string.sub(text, 1, limit) end
    return text
end

local function MakeNameLink()
    local dialog = ZO_ArmoryBuildSettingsDialog
    if nameLink or not dialog then return end
    local edit = dialog:GetNamedChild("ContentContainerEdit")
    local box = dialog:GetNamedChild("ContentContainerEditBox")
    if not edit or not box then return end
    nameLink = WINDOW_MANAGER:CreateControl("FurysArmory_StyleNameSuggest", dialog, CT_LABEL)
    nameLink:SetFont(A.Theme.Font(LibFury.FONT_16))
    nameLink:SetColor(A.Theme.GOOD:UnpackRGBA())
    nameLink:SetText(GetString(LIBFURY_W_SUGGEST_A_NAME))
    nameLink:SetAnchor(BOTTOMRIGHT, edit, TOPRIGHT, 0, -3)
    nameLink:SetMouseEnabled(true)
    nameLink:SetHandler("OnMouseUp", function(_, _, upInside)
        if not upInside then return end
        local buildData = dialog.object and dialog.object.selectedBuildData
        if not buildData then return end
        local text = A.SuggestBuildName(buildData:GetBuildIndex())
        if text == "" then
            ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.NEGATIVE_CLICK, GetString(FURYSARMORY_NOTHING_TO_NAME_THIS_BUILD_BY))
            return
        end
        PlaySound(SOUNDS.DEFAULT_CLICK)
        box:SetText(text)
        box:TakeFocus()
    end)
    A.Theme.Tip(nameLink, GetString(FURYSARMORY_FURY_S_ARMORY_TOOLSET_FILLS_IN) ..
        GetString(FURYSARMORY_ROLE_TANK_HEAL_OR_DPS_THE) ..
        GetString(FURYSARMORY_THEN_UP_TO_THREE_GEAR_SETS) ..
        GetString(FURYSARMORY_EXAMPLE_TANK_ARC_DK_NB_NULL))
end

local screenHooked = false

-- Hooks the armory screen once, the first time either switch is on.
local function HookScreen()
    if screenHooked then return end
    screenHooked = true
    SecurePostHook(ARMORY_KEYBOARD, "RefreshBuilds", OnBuildsRefreshed)

    -- Locked builds: the game's Save asks nothing and changes nothing (keyboard and gamepad).
    ZO_PreHook(ZO_ARMORY_MANAGER, "ShowBuildOperationConfirmationDialog", function(_, operationType, buildIndex)
        if operationType == ARMORY_BUILD_OPERATION_TYPE_SAVE and IsLocked(buildIndex) then
            ZO_Alert(UI_ALERT_CATEGORY_ALERT, SOUNDS.NEGATIVE_CLICK, LockedText(buildIndex))
            return true
        end
    end)
    -- and the keyboard Save button shows as greyed out on a locked build
    for _, desc in ipairs(ARMORY_KEYBOARD.keybindStripDescriptor or {}) do
        if desc.keybind == "UI_SHORTCUT_SECONDARY" and type(desc.enabled) == "function" then
            local gameEnabled = desc.enabled
            desc.enabled = function(...)
                local buildIndex = ARMORY_KEYBOARD.selectedBuildIndex
                if IsLocked(buildIndex) then
                    return false, function() return LockedText(buildIndex) end
                end
                return gameEnabled(...)
            end
        end
    end
end

local function RefreshScreen()
    local sv = S()
    if sv.armoryShowLook or sv.armoryLock or sv.armorySort or sv.armoryLoaded then HookScreen() end
    if sv.armorySort then MakeSortLabel() end
    if sv.armoryNames then MakeNameLink() end
    if nameLink then nameLink:SetHidden(not sv.armoryNames) end
    RefreshSortLabel()
    if ARMORY_KEYBOARD_FRAGMENT:IsShowing() then
        ARMORY_KEYBOARD:RefreshBuilds()   -- the game's refresh; our hook sorts and adds our parts
    else
        RefreshEntries()
    end
end

------------------------------------------------------------------------------
-- Loading
------------------------------------------------------------------------------
local NextStep

-- 2026.12.20.05: true while the build's look is still going back on (see A.LookBusy)
function A.StyleBusy() return current ~= nil or #queue > 0 end

local function KindWords(kindType)
    for _, kind in ipairs(KINDS) do
        if kind.type == kindType then return kind.words end
    end
    return "?"
end

local function Data(id)
    return ZO_COLLECTIBLE_DATA_MANAGER:GetCollectibleDataById(id)
end

local function IsDone(step)
    if step.style then
        return (GetActiveProgressionSkillAbilityFxOverrideCollectibleId(step.style)) == step.id
    end
    -- 2026.12.14.21: a pet the game hides (house) still counts as out: using it again would put it away
    if step.id ~= 0 and IsCollectibleActive(step.id, PLAYER) then return true end
    return (GetActiveCollectibleByType(step.type, PLAYER)) == step.id
end

-- What we asked the game for last, so a refusal can say what it was.
local lastDid = nil
local WATCH = A.name .. "ArmoryWatch"

local function OnUseResult(_, result)
    if result == COLLECTIBLE_USAGE_BLOCK_REASON_NOT_BLOCKED then return end
    if lastDid then
        A.Theme.Chat(zo_strformat(GetString(FURYSARMORY_ARMORY_STYLE_THE_GAME_REFUSED_2), tostring(lastDid)), "style", "imp")
    else
        A.Theme.Chat(GetString(FURYSARMORY_ARMORY_STYLE_THE_GAME_REFUSED_A), "style", "imp")
    end
end

local function StopWatch()
    EVENT_MANAGER:UnregisterForUpdate(WATCH)
    EVENT_MANAGER:UnregisterForEvent(WATCH, EVENT_COLLECTIBLE_USE_RESULT)
    lastDid = nil
end

local function Watch()
    StopWatch()
    EVENT_MANAGER:RegisterForEvent(WATCH, EVENT_COLLECTIBLE_USE_RESULT, OnUseResult)
end

local function CollectibleWords(id)
    return ZO_CachedStrFormat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(id))
end

-- Random mount setting, only when the game would take it (favorites needs a favorite mount).
local function SetRandom(randomType)
    if GetRandomMountType(PLAYER) == randomType then return end
    local data = ZO_RandomMountCollectibleData:New(randomType)
    if randomType ~= RANDOM_MOUNT_TYPE_NONE and data:IsBlocked(PLAYER) then
        A.Theme.Chat(string.format(GetString(FURYSARMORY_SKIPPED_THE_MOUNT_SETTING_FOR_THIS), data:GetName()), "style", "minor")
        wantRandom = nil   -- don't try it again at the end
        return
    end
    lastDid = GetString(LIBFURY_W_THE_RANDOM_MOUNT_SETTING)
    SetRandomMountType(randomType, PLAYER)
end

local function Finish()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_COLLECTIBLE_UPDATED)
    -- using a single mount can switch random mounts off, so the random setting goes back last
    if wantRandom ~= nil then SetRandom(wantRandom) end
    wantRandom = nil
    if putBack > 0 then
        A.Theme.Chat(string.format(GetString(FURYSARMORY_PUT_BACK_COLLECTIBLE_FOR_THIS_BUILD), putBack, putBack == 1 and "" or GetString(FURYSARMORY_PLURAL_S)), "style", "minor")
    end
    putBack = 0
    -- keep listening a few seconds for a late refusal, then stop
    EVENT_MANAGER:UnregisterForUpdate(WATCH)
    EVENT_MANAGER:RegisterForUpdate(WATCH, 5000, StopWatch)
end

local function Later(ms)
    EVENT_MANAGER:UnregisterForUpdate(STEP)
    EVENT_MANAGER:RegisterForUpdate(STEP, ms, function()
        EVENT_MANAGER:UnregisterForUpdate(STEP)
        NextStep()
    end)
end

-- Runs the queue one collectible at a time.
NextStep = function()
    if current then
        -- the last one confirmed, or its time ran out
        if IsDone(current) then putBack = putBack + 1 end
        current = nil
    end
    -- the game refuses collectibles while you are in a fight or still at the Armory (or any
    -- other interaction), so the look goes back on once you step away
    if IsUnitInCombat("player") or GetInteractionType() ~= INTERACTION_NONE then
        Later(1000)
        return
    end
    local step = table.remove(queue, 1)
    while step and IsDone(step) do step = table.remove(queue, 1) end
    if not step then
        Finish()
        return
    end
    if step.style and step.id == 0 then
        -- no style on this skill: using the style that is on takes it off, as the game's own
        -- skill style window does
        local data = Data(GetActiveProgressionSkillAbilityFxOverrideCollectibleId(step.style))
        if not data or data:IsBlocked(PLAYER) or not data:IsUsable(PLAYER) then
            Later(GAP_MS)
            return
        end
        lastDid = zo_strformat(GetString(FURYSARMORY_TAKING_OFF_THE_SKILL_STYLE_2), tostring(data:GetFormattedName()))
        data:Use(PLAYER)
    elseif step.id == 0 and (step.type == COLLECTIBLE_CATEGORY_TYPE_VANITY_PET or step.type == COLLECTIBLE_CATEGORY_TYPE_MOUNT) then
        -- pets and mounts have no "default" to go back to: the game refuses that. A pet is put
        -- away by using the one that is out, as the Collections window does. A mount stays.
        local data = Data(GetActiveCollectibleByType(step.type, PLAYER))
        if step.type == COLLECTIBLE_CATEGORY_TYPE_MOUNT or not data or data:IsBlocked(PLAYER) or not data:IsUsable(PLAYER) then
            Later(GAP_MS)
            return
        end
        lastDid = zo_strformat(GetString(FURYSARMORY_PUTTING_AWAY_YOUR_PET_2), tostring(data:GetFormattedName()))
        data:Use(PLAYER)
    elseif step.id == 0 then
        lastDid = zo_strformat(GetString(FURYSARMORY_TAKING_OFF_YOUR_2), tostring(KindWords(step.type)))
        SetCollectibleCategoryTypeToDefault(step.type, PLAYER)
    else
        local data = Data(step.id)
        if not data or not data:IsUnlocked() then
            Later(GAP_MS)   -- no longer owned: skip it
            return
        end
        if data:IsBlocked(PLAYER) then
            if not step.style then pending[step.type] = step.id end   -- can't be used here: next zone
            Later(GAP_MS)
            return
        end
        if (data:GetCooldownAndDurationMs()) > 0 then   -- 2026.12.10.01: was data:IsOnCooldown(), which the game doesn't have
            table.insert(queue, 1, step)
            Later(1000)
            return
        end
        if not data:IsUsable(PLAYER) then
            -- the game would refuse it ("You can't use this collectible."): skip it and say which
            A.Theme.Chat(string.format(GetString(FURYSARMORY_SKIPPED_FOR_THIS_BUILD_THE_GAME), CollectibleWords(step.id)), "style", "minor")
            Later(GAP_MS)
            return
        end
        lastDid = ((step.style) and zo_strformat(GetString(FURYSARMORY_SKILL_STYLE_5), tostring(CollectibleWords(step.id))) or zo_strformat(GetString(FURYSARMORY_TEXT), tostring(CollectibleWords(step.id))))
        data:Use(PLAYER)
    end
    current = step
    Later(WAIT_MS)
end

local function OnCollectibleUpdated()
    if current and IsDone(current) then Later(GAP_MS) end
end

local function Start()
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_COLLECTIBLE_UPDATED, OnCollectibleUpdated)
    current = nil
    Later(GAP_MS)
end

local function OnRestored(_, result, buildIndex)
    if result ~= ARMORY_BUILD_RESTORE_RESULT_SUCCESS then return end
    Stamp(buildIndex, false)
    Remember(buildIndex)
    RefreshLoaded()
    local sv = S()
    if not sv.armoryStyle then return end
    local look = Store()[buildIndex]
    if not look then
        A.Theme.Chat(zo_strformat(GetString(FURYSARMORY_HAS_NO_SAVED_LOOK_YET_SAVE_THE), tostring(BuildName(buildIndex))), "style", "minor")
        return
    end
    queue, pending = {}, {}
    -- a build saved with a random mount (favorites or any) gets that setting back, not the one
    -- mount that happened to be out when it was saved
    local random = look.randomMount ~= nil and look.randomMount ~= RANDOM_MOUNT_TYPE_NONE
    for _, kind in ipairs(KINDS) do
        local id = look.collectibles[kind.type]
        if id ~= nil and not (random and kind.type == COLLECTIBLE_CATEGORY_TYPE_MOUNT) then
            queue[#queue + 1] = { type = kind.type, id = id }
        end
    end
    if sv.armorySkillStyles and look.styles then
        for progressionId, id in pairs(look.styles) do
            queue[#queue + 1] = { style = progressionId, id = id }
        end
    end
    Watch()
    wantRandom = look.randomMount
    if look.randomMount ~= nil then SetRandom(look.randomMount) end
    if sv.armoryTitle and look.title ~= nil and TitleName() ~= look.title then SelectTitleByName(look.title) end
    if sv.armoryRole and look.role ~= nil and GetSelectedLFGRole() ~= look.role and CanUpdateSelectedLFGRole() then
        UpdateSelectedLFGRole(look.role)
    end
    putBack = 0
    Start()
end

-- Arriving somewhere new: put back what couldn't be used in the last place.
local function OnPlayerActivated()
    if next(pending) == nil then return end
    for kindType, id in pairs(pending) do queue[#queue + 1] = { type = kindType, id = id } end
    pending = {}
    Watch()
    Start()
end

------------------------------------------------------------------------------
-- Settings: what each build of this character saves
------------------------------------------------------------------------------

function A.ShowStyleLooks()
    local store = Store()
    local any = false
    for buildIndex = 1, GetNumUnlockedArmoryBuilds() do
        local look = store[buildIndex]
        if look then
            any = true
            local parts = {}
            for _, kind in ipairs(KINDS) do
                local id = look.collectibles[kind.type]
                if id and id ~= 0 then
                    parts[#parts + 1] = KindWords(kind.type) .. " " .. ZO_CachedStrFormat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(id))
                end
            end
            if look.title and look.title ~= "" then parts[#parts + 1] = zo_strformat(GetString(FURYSARMORY_TITLE_3), tostring(look.title)) end
            if look.role then parts[#parts + 1] = zo_strformat(GetString(FURYSARMORY_ROLE_5), GetString("SI_LFGROLE", look.role)) end
            if look.styles then
                local k = 0
                for _, id in pairs(look.styles) do
                    if id ~= 0 then k = k + 1 end
                end
                parts[#parts + 1] = string.format(GetString(FURYSARMORY_SKILL_STYLE_4), k, k == 1 and "" or GetString(FURYSARMORY_PLURAL_S))
            end
            A.Msg(BuildName(buildIndex) .. ": " .. (#parts > 0 and table.concat(parts, ", ") or GetString(FURYSARMORY_NOTHING_OUT)))
        end
    end
    if not any then A.Msg(GetString(FURYSARMORY_NO_ARMORY_BUILD_OF_THIS_CHARACTER)) end
end

local fragmentHooked = false

function A.RefreshStyle()
    local sv = S()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_ARMORY_BUILD_SAVE_RESPONSE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_ARMORY_BUILD_RESTORE_RESPONSE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
    if sv.armoryStyle or sv.armoryLoaded or sv.armoryShowLook or sv.armorySort or sv.armoryNames then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ARMORY_BUILD_SAVE_RESPONSE, OnSaved)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ARMORY_BUILD_RESTORE_RESPONSE, OnRestored)
    end
    if sv.armoryStyle then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    end
    if sv.armoryLoaded and not fragmentHooked then
        fragmentHooked = true
        ARMORY_KEYBOARD_FRAGMENT:RegisterCallback("StateChange", OnArmoryShown)
    end
    RefreshLoaded()
    RefreshScreen()
end

------------------------------------------------------------------------------
-- Bringing it over from Quality of Life (2026.12.16.10)
-- Quality of Life kept all of this in its own saved file, under field names starting with
-- "armory". They are copied as they are (every character and every account on this PC, since
-- both addons keep one set per PC). Quality of Life's copy is only read, never changed, so this
-- can always be run again. It needs Quality of Life on at the same login: the game only loads
-- the saved file of an addon that is on.
------------------------------------------------------------------------------
local SWITCH_WORDS = {
    { "armoryStyle", GetString(FURYSARMORY_SAVE_MY_LOOK) }, { "armoryTitle", GetString(FURYSARMORY_THE_TITLE_TOO) }, { "armoryRole", GetString(FURYSARMORY_THE_GROUP_FINDER_ROLE_TOO) },
    { "armorySkillStyles", GetString(LIBFURY_W_SKILL_STYLES_TOO) }, { "armoryLoaded", GetString(FURYSARMORY_CURRENT_BUILD_2) }, { "armoryShowLook", GetString(FURYSARMORY_SHOW_THE_SAVED_LOOK) },
    { "armoryLock", GetString(FURYSARMORY_LOCK_BUTTON) }, { "armorySort", GetString(FURYSARMORY_SORT_2) }, { "armoryNames", GetString(LIBFURY_W_SUGGEST_BUILD_NAMES) },
}

-- Quality of Life's saved settings, or nil when Quality of Life isn't on.
local function QolSaved()
    local qol = FurysQualityOfLife
    if qol == nil or qol.SV == nil then return nil end
    return qol.SV()
end

-- True when Quality of Life has anything of Armory style: a switch on or a saved look.
-- 2026.12.16.12: the fields by name. Quality of Life's settings come through the game's saved
-- settings object, and a pairs() over that object finds nothing (.10 imported nothing because of it).
local QOL_FIELDS = {
    "armory", "armoryLastLoaded", "armoryLastOut", "armoryLoaded", "armoryLock", "armoryLocks", "armoryNames",
    "armoryRole", "armoryShowLook", "armorySkillStyles", "armorySort", "armorySortBy", "armoryStyle",
    "armoryTimes", "armoryTitle",
}

local function QolHasStyle(qsv)
    if qsv == nil then return false end
    for _, key in ipairs(QOL_FIELDS) do
        local value = qsv[key]
        if key ~= "armorySortBy" and (value == true or (type(value) == "table" and next(value) ~= nil)) then return true end
    end
    return false
end

-- What was brought over, for the pop-up.
local function Summary(style)
    local builds, chars, locks = 0, 0, 0
    for _, perChar in pairs(style.armory or {}) do
        chars = chars + 1
        for _ in pairs(perChar) do builds = builds + 1 end
    end
    for _, perChar in pairs(style.armoryLocks or {}) do
        for _, locked in pairs(perChar) do
            if locked then locks = locks + 1 end
        end
    end
    local on = {}
    for _, pair in ipairs(SWITCH_WORDS) do
        if style[pair[1]] then on[#on + 1] = pair[2] end
    end
    return string.format(GetString(FURYSARMORY_SAVED_LOOKS_ARMORY_BUILD_ON_CHARACTER),
        builds, builds == 1 and "" or GetString(FURYSARMORY_PLURAL_S), chars, chars == 1 and "" or GetString(FURYSARMORY_PLURAL_S), locks, #on > 0 and table.concat(on, ", ") or GetString(FURYSARMORY_NONE))
end

-- Copies Quality of Life's Armory style settings and saved looks over Fury's Armory Toolset's own.
-- Returns false when there is nothing to copy.
local function Copy()
    local qsv = QolSaved()
    if not QolHasStyle(qsv) then return false end
    local sv = A.SV()
    local style = {}
    for _, key in ipairs(QOL_FIELDS) do
        local value = qsv[key]
        if type(value) == "table" then style[key] = ZO_DeepTableCopy(value) else style[key] = value end
    end
    sv.style = style
    sv.styleFrom = os.time()
    -- 2026.12.16.14: looks live on variations now; the armory's own look switches stay off, and
    -- every character moves its looks again (variations that have one keep theirs)
    if sv.looksMoved then A.LookSwitchesOff() end
    sv.looksMovedChars = {}
    A.RefreshStyle()
    -- Quality of Life steps aside now, not only at the next login
    if FurysQualityOfLife.RefreshArmory then FurysQualityOfLife.RefreshArmory() end
    A.RefreshSettings()
    return true
end

local function Imported(title)
    local moved = A.MoveLooks(true)
    A.Theme.Confirm(title, GetString(FURYSARMORY_YOUR_ARMORY_STYLE_SETTINGS_AND_SAVED) .. Summary(A.StyleSV()) ..
        (moved and ("\n\n" .. moved) or "") ..
        GetString(FURYSARMORY_QUALITY_OF_LIFE_NO_LONGER_DOES),
        GetString(FURYSARMORY_GOT_IT), function() end, nil, "info")
end

-- The first time Fury's Armory Toolset is on with Quality of Life's Armory style data found: by itself.
-- Returns true when it showed its pop-up.
function A.AutoImportStyle()
    if A.SV().styleFrom or not A.IsOn() then return false end
    if Copy() then
        Imported(GetString(FURYSARMORY_BROUGHT_OVER_FROM_QUALITY_OF_LIFE))
        return true
    end
    return false
end

-- The settings button: asks first, since it replaces what Fury's Armory Toolset has now.
function A.ImportStyle()
    if not QolHasStyle(QolSaved()) then
        A.Theme.Confirm(GetString(FURYSARMORY_IMPORT_FROM_QUALITY_OF_LIFE), GetString(FURYSARMORY_NOTHING_TO_BRING_OVER_QUALITY_OF), GetString(FURYSARMORY_GOT_IT), function() end, nil, "info")
        return
    end
    A.Theme.Confirm(GetString(FURYSARMORY_IMPORT_FROM_QUALITY_OF_LIFE), GetString(FURYSARMORY_REPLACE_FURY_S_ARMORY_TOOLSET_S), GetString(FURYSARMORY_IMPORT), function()
        if Copy() then Imported(GetString(FURYSARMORY_BROUGHT_OVER_FROM_QUALITY_OF_LIFE)) end
    end)
end

function A.StyleImportedText()
    local at = A.SV().styleFrom
    if not at then return GetString(FURYSARMORY_NOT_BROUGHT_OVER_FROM_QUALITY_OF) end
    return zo_strformat(GetString(FURYSARMORY_BROUGHT_OVER_FROM_QUALITY_OF_LIFE_ON), tostring(A.Theme.Date(at)))
end

------------------------------------------------------------------------------
-- Looks move to the variations (2026.12.16.14, Albert: "Move the base armory styles to all the
-- variations that use them, not the game's armory"). An armory base holds no skills, so it
-- can't keep skill styles; a variation can.
--   Once: Look per variation is turned on and the armory's own look switches (Save my look,
--   title, role, skill styles, Show the saved look) are turned off, so loading an armory build
--   no longer changes your look. Their old values are kept in sv.looksWere.
--   Once per character: each variation without a look of its own gets the saved look of the
--   armory build it belongs to (the build it was made from, else the build holding its curse
--   and mundus). Skill styles only for skills the variation has; the outfit from the armory
--   build; the group finder role only when the variation has none. The old armory looks stay
--   in the saved file, unused.
------------------------------------------------------------------------------
local LOOK_SWITCHES = { "armoryStyle", "armoryShowLook", "armoryTitle", "armoryRole", "armorySkillStyles" }

function A.LookSwitchesOff()
    local st = A.StyleSV()
    for _, key in ipairs(LOOK_SWITCHES) do st[key] = false end
end

local function SlotFor(var, armory)
    local low = zo_strlower(var.name or "")
    if var.fromArmory then
        for _, base in ipairs(armory) do
            local name = zo_strlower(base.name)
            if low == name or low == name .. " (armory)" then return base.slot end
        end
    end
    if var.snap.anyBase then return nil end   -- a shared build goes on any base
    for _, base in ipairs(armory) do
        if A.SameBase(base, var.snap) then return base.slot end
    end
end

local function VarLook(old, snap, slot)
    local look = { c = {}, random = old.randomMount, title = old.title, styles = {} }
    for kindType, id in pairs(old.collectibles or {}) do look.c[kindType] = id end
    look.outfit = GetArmoryBuildEquippedOutfitIndex(slot) or 0
    if old.styles then
        local has = {}
        for _, e in ipairs(A.Skills(snap)) do
            local skill = not e.p and A.SkillData(e.l, e.i)
            if skill and skill.progressionId then has[skill.progressionId] = true end
        end
        for pid, id in pairs(old.styles) do
            if has[pid] then look.styles[pid] = id end
        end
    end
    return look
end

-- quiet = true: returns the words for a pop-up instead of showing one (nil when nothing moved).
function A.MoveLooks(quiet)
    local sv = A.SV()
    if not A.IsOn() then return nil end
    if not sv.looksMoved then
        sv.looksWere = {}
        local st = A.StyleSV()
        for _, key in ipairs(LOOK_SWITCHES) do sv.looksWere[key] = st[key] end
        A.LookSwitchesOff()
        sv.look = true
        sv.looksMoved = os.time()
        A.RefreshStyle()
        A.RefreshSettings()
    end
    local char = GetCurrentCharacterId()
    sv.looksMovedChars = sv.looksMovedChars or {}
    if sv.looksMovedChars[char] then return nil end
    sv.looksMovedChars[char] = true
    local store = (A.StyleSV().armory or {})[char] or {}
    if next(store) == nil then return nil end
    local armory = A.ArmoryBases()
    local vars = {}
    for _, var in pairs(A.Char().vars) do vars[#vars + 1] = var end
    for _, var in pairs(A.Shared().vars) do vars[#vars + 1] = var end
    local moved, roles = 0, 0
    for _, var in ipairs(vars) do
        if var.snap and not var.snap.look then
            local slot = SlotFor(var, armory)
            local old = slot and store[slot]
            if old then
                var.snap.look = VarLook(old, var.snap, slot)
                moved = moved + 1
                if var.snap.role == nil and old.role and old.role ~= LFG_ROLE_INVALID then
                    var.snap.role = old.role
                    roles = roles + 1
                end
            end
        end
    end
    if moved == 0 then return nil end
    A.RefreshWindow()
    local text = ((moved == 1) and zo_strformat(GetString(FURYSARMORY_LOOKS_NOW_GO_WITH_YOUR_VARIATIONS_1), moved) or zo_strformat(GetString(FURYSARMORY_LOOKS_NOW_GO_WITH_YOUR_VARIATIONS_1_2), moved))
    if roles > 0 then text = text .. zo_strformat(GetString(FURYSARMORY_ALSO_GOT_ITS_GROUP_FINDER_ROLE), roles) end
    if quiet then return text end
    A.Theme.Confirm(GetString(FURYSARMORY_LOOKS_MOVED_TO_YOUR_VARIATIONS), text, GetString(FURYSARMORY_GOT_IT), function() end, nil, "info")
    return text
end
