-- Armory style: the armory screen, and putting the look back after a load. See Armory.lua.

local QOL = FurysQualityOfLife
local TitleName = LibFury.Look.Title
local I = QOL.armoryInner
local S, LookWanted, KINDS, Store, BuildName, Remember = I.S, I.LookWanted, I.KINDS, I.Store, I.BuildName, I.Remember
local RefreshLoaded, MakeLoaded, SortAgain, Stamp, OnSaved = I.RefreshLoaded, I.MakeLoaded, I.SortAgain, I.Stamp, I.OnSaved
local IsLocked, SortList, RefreshSortLabel, MakeSortLabel = I.IsLocked, I.SortList, I.RefreshSortLabel, I.MakeSortLabel
local MakeNameLink = I.MakeNameLink

local EVENT_NAME = QOL.name .. "Armory"

local pending = {}     -- type -> id that couldn't be used here (put back on the next zone)

local function OnArmoryShown(_, newState)
    if newState ~= SCENE_FRAGMENT_SHOWING then return end
    MakeLoaded()
    RefreshLoaded()
end

local function LockedText(buildIndex)
    return string.format(GetString(SI_FURYSQUALITYOFLIFE_BUILD_IS_LOCKED_SO_IT_CAN_T), BuildName(buildIndex))
end

local function OnBuildsRefreshed(_, scrollToSelected)
    SortList(scrollToSelected)
    RefreshLoaded()
    I.RefreshEntries()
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
            PlaySound(SOUNDS.NEGATIVE_CLICK); QOL.Theme.Note(LockedText(buildIndex), "bad")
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
    if I.nameLink then I.nameLink:SetHidden(not sv.armoryNames) end
    RefreshSortLabel()
    if ARMORY_KEYBOARD_FRAGMENT:IsShowing() then
        ARMORY_KEYBOARD:RefreshBuilds()   -- the game's refresh; our hook sorts and adds our parts
    else
        I.RefreshEntries()
    end
end

-- Loading
local function KindWords(kindType)
    for _, kind in ipairs(KINDS) do
        if kind.type == kindType then return kind.words end
    end
    return "?"
end

local function CollectibleWords(id)
    return ZO_CachedStrFormat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(id))
end

local function Tell(id, ...)
    QOL.Msg(select("#", ...) > 0 and string.format(GetString(id), ...) or GetString(id), "armory", "minor")
end

local function Refused(what)
    QOL.Msg(what and string.format(GetString(SI_FURYSQUALITYOFLIFE_ARMORY_STYLE_THE_GAME_REFUSED_WHAT), what)
        or GetString(SI_FURYSQUALITYOFLIFE_ARMORY_STYLE_THE_GAME_REFUSED_A), "armory", "imp")
end

local function LookDone(count)
    if count == 1 then
        Tell(SI_FURYSQUALITYOFLIFE_PUT_BACK_1_COLLECTIBLE_FOR_THIS_BUILD)
    elseif count > 1 then
        Tell(SI_FURYSQUALITYOFLIFE_PUT_BACK_N_COLLECTIBLES_FOR_THIS_BUILD, count)
    end
end

local queue = LibFury.Look.Queue(EVENT_NAME, {
    OffStyle = function(name) return string.format(GetString(SI_FURYSQUALITYOFLIFE_TAKING_OFF_THE_SKILL_STYLE_NAME), name) end,
    OffPet = function(name) return string.format(GetString(SI_FURYSQUALITYOFLIFE_PUTTING_AWAY_YOUR_PET_NAME), name) end,
    OffKind = function(kindType) return string.format(GetString(SI_FURYSQUALITYOFLIFE_TAKING_OFF_YOUR_KIND), KindWords(kindType)) end,
    Style = function(id) return string.format(GetString(SI_FURYSQUALITYOFLIFE_NAME_SKILL_STYLE), CollectibleWords(id)) end,
    Item = CollectibleWords,
}, {
    Refused = Refused,
    -- can't be used here: next zone
    Blocked = function(step) if not step.style then pending[step.type] = step.id end end,
    -- the game would refuse it ("You can't use this collectible."): skipped, and chat says which
    CantUse = function(id) Tell(SI_FURYSQUALITYOFLIFE_SKIPPED_FOR_THIS_BUILD_THE_GAME, CollectibleWords(id)) end,
    RandomBlocked = function(name) Tell(SI_FURYSQUALITYOFLIFE_SKIPPED_THE_MOUNT_SETTING_FOR_THIS, name) end,
    Done = LookDone,
})

local function OnRestored(_, result, buildIndex)
    if result ~= ARMORY_BUILD_RESTORE_RESULT_SUCCESS then return end
    queue:Stop()   -- the last build's look may still be going on (it waits while you stand at the armory)
    pending = {}
    Stamp(buildIndex, false)
    SortAgain()
    Remember(buildIndex)
    RefreshLoaded()
    local sv = S()
    if not LookWanted() then return end
    local look = Store()[buildIndex]
    if not look then
        QOL.Msg(string.format(GetString(SI_FURYSQUALITYOFLIFE_BUILD_HAS_NO_SAVED_LOOK_YET_SAVE), BuildName(buildIndex)), "armory", "minor")
        return
    end
    -- a build saved with a random mount (favorites or any) gets that setting back, not the one
    -- mount that happened to be out when it was saved
    local random = look.randomMount ~= nil and look.randomMount ~= RANDOM_MOUNT_TYPE_NONE
    for _, kind in ipairs(KINDS) do
        local id = look.collectibles[kind.type]
        if id ~= nil and not (random and kind.type == COLLECTIBLE_CATEGORY_TYPE_MOUNT) then
            queue:Add({ type = kind.type, id = id })
        end
    end
    if sv.armorySkillStyles and look.styles then
        for progressionId, id in pairs(look.styles) do
            queue:Add({ style = progressionId, id = id })
        end
    end
    queue:Start(look.randomMount)
    if sv.armoryTitle and look.title ~= nil and TitleName() ~= look.title then
        LibFury.Look.PickTitle(look.title)
    end
    if sv.armoryRole and look.role ~= nil and GetSelectedLFGRole() ~= look.role and CanUpdateSelectedLFGRole() then
        UpdateSelectedLFGRole(look.role)
    end
end

-- Arriving somewhere new: put back what couldn't be used in the last place.
local function OnPlayerActivated()
    if next(pending) == nil then return end
    for kindType, id in pairs(pending) do queue:Add({ type = kindType, id = id }) end
    pending = {}
    queue:Start()
end

-- Settings: what each build of this character saves

-- What a saved look holds, as words: collectibles, title, role and the number of skill styles.
local function LookWords(look)
    local parts = {}
    for _, kind in ipairs(KINDS) do
        local id = look.collectibles[kind.type]
        if id and id ~= 0 then
            parts[#parts + 1] = KindWords(kind.type) .. " " .. ZO_CachedStrFormat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(id))
        end
    end
    if look.title and look.title ~= "" then
        parts[#parts + 1] = string.format(GetString(SI_FURYSQUALITYOFLIFE_TITLE_NAME), look.title)
    end
    if look.role then
        parts[#parts + 1] = string.format(GetString(SI_FURYSQUALITYOFLIFE_ROLE_NAME), GetString("SI_LFGROLE", look.role))
    end
    if look.styles then
        local k = 0
        for _, id in pairs(look.styles) do
            if id ~= 0 then k = k + 1 end
        end
        parts[#parts + 1] = k == 1 and GetString(SI_FURYSQUALITYOFLIFE_N1_SKILL_STYLE)
            or string.format(GetString(SI_FURYSQUALITYOFLIFE_N_SKILL_STYLES), k)
    end
    return parts
end

function QOL.ShowArmoryLooks()
    local store = Store()
    local any = false
    for buildIndex = 1, GetNumUnlockedArmoryBuilds() do
        local look = store[buildIndex]
        if look then
            any = true
            local parts = LookWords(look)
            QOL.Msg(BuildName(buildIndex) .. ": "
                .. (#parts > 0 and table.concat(parts, ", ") or GetString(SI_FURYSQUALITYOFLIFE_NOTHING_OUT)))
        end
    end
    if not any then QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_NO_ARMORY_BUILD_OF_THIS_CHARACTER)) end
end

local fragmentHooked = false

function QOL.RefreshArmory()
    local sv = S()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_ARMORY_BUILD_SAVE_RESPONSE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_ARMORY_BUILD_RESTORE_RESPONSE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
    if sv.armoryStyle or sv.armoryLoaded or sv.armoryShowLook or sv.armorySort or sv.armoryNames then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ARMORY_BUILD_SAVE_RESPONSE, OnSaved)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ARMORY_BUILD_RESTORE_RESPONSE, OnRestored)
    end
    if sv.armoryStyle then   -- (what waits is only filled while the look is ours to put back)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    end
    if sv.armoryLoaded and not fragmentHooked then
        fragmentHooked = true
        ARMORY_KEYBOARD_FRAGMENT:RegisterCallback("StateChange", OnArmoryShown)
    end
    RefreshLoaded()
    RefreshScreen()
end

-- True while a build's look is still going back on, one collectible at a time. Fury's Armory
-- Toolset asks before it calls the banker assistant (the game refuses an assistant meanwhile).
function QOL.ArmoryBusy() return queue:Busy() end

-- Back from Fury's Armory Toolset. For a few days Armory Toolset ran Armory style with
-- its own copy of these settings (FurysArmory_SV.style, the same field names), so what was changed
-- there since is newer than what is here.
local BACK_FIELDS = {
    "armory", "armoryLastLoaded", "armoryLoaded", "armoryLock", "armoryLocks", "armoryNames",
    "armoryRole", "armoryShowLook", "armorySkillStyles", "armorySort", "armorySortBy", "armoryStyle",
    "armoryTimes", "armoryTitle",
}

function QOL.ArmoryBringBack()
    local sv = QOL.SV()
    if sv.armoryBack then return end
    local fa = FurysArmory
    -- Armory Toolset isn't on: nothing to read
    if fa == nil or fa.SV == nil or fa.SV() == nil then
        return
    end
    -- an older one still runs its copy: wait for its update
    if fa.RefreshStyle ~= nil then
        return
    end
    sv.armoryBack = GetTimeStamp()
    -- Armory Toolset is installed but turned off: its copy was not running, this one was, so what
    -- is here is the newer of the two and stays.
    if fa.IsOn == nil or not fa.IsOn() then return end
    local style = fa.SV().style
    if type(style) ~= "table" then return end
    local imported = fa.SV().styleFrom ~= nil   -- it took everything over from here, so all of it is newer
    local any = false
    for _, key in ipairs(BACK_FIELDS) do
        local value = style[key]
        if type(value) == "table" then
            if imported or next(value) ~= nil then
                sv[key] = ZO_DeepTableCopy(value)
                any = true
            end
        elseif value ~= nil and (imported or value == true) then
            sv[key] = value
            any = true
        end
    end
    if not any then return end
    QOL.RefreshArmory()
    QOL.Theme.Confirm(GetString(SI_LIBFURY_W_ARMORY_STYLE), GetString(SI_FURYSQUALITYOFLIFE_ARMORY_BACK), GetString(SI_OK), function() end,
        nil, "info")
end

function QOL.InitArmory()
    QOL.RefreshArmory()
end
