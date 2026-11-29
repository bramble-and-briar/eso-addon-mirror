-- Fury's Quality of Life - armory style
-- Idea from Armory Style Manager by @CyberOnEso, @Dekakaruk and loosej (credited in the settings,
-- README and ESOUI page). Our own code.
--
-- The game's Armory saves your gear, skills, champion points and outfit, but not the rest of
-- your look. With this on, saving an armory build also saves (for this character) what you have
-- out: costume, hat, hair, skin, polymorph, markings, jewelry, personality, mount (and random
-- mount), non-combat pet, and with their own switches your title and group finder role.
-- Loading that build puts them back one at a time: each waits until the game confirms it, and
-- nothing is changed while you are in combat. A pet or mount you can't use where you are (a
-- house, Cyrodiil) goes back when you next arrive where you can.
-- It doesn't add anything to the armory screen; a chat line says what was saved or put back.
-- The title is saved by its name, so unlocking a new title can't shift it.
-- Its own switch shows "Last loaded: <build>" at the top of the armory screen (keyboard). The
-- game doesn't tell addons which build is loaded, so this remembers the last build you loaded
-- or saved on this character. It is one label laid over the screen's empty strip under the
-- title, made by us and anchored to the game's window: nothing of the game's is replaced.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "Armory"
local STEP = QOL.name .. "ArmoryStep"
local PLAYER = GAMEPLAY_ACTOR_CATEGORY_PLAYER
local WAIT_MS = 3000       -- how long one collectible may take to confirm
local GAP_MS = 250         -- pause between two collectibles

-- The kinds of collectibles saved: { game constant name, words }.
local KIND_NAMES = {
    { "COSTUME", "costume" }, { "HAT", "hat" }, { "HAIR", "hair" }, { "SKIN", "skin" },
    { "POLYMORPH", "polymorph" }, { "HEAD_MARKING", "head markings" }, { "BODY_MARKING", "body markings" },
    { "FACIAL_HAIR_HORNS", "facial hair or horns" }, { "FACIAL_ACCESSORY", "major adornment" },
    { "PIERCING_JEWELRY", "minor adornment" }, { "PERSONALITY", "personality" },
    { "MOUNT", "mount" }, { "VANITY_PET", "pet" },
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

local function Store()
    local sv = QOL.SV()
    local char = GetCurrentCharacterId()
    sv.armory = sv.armory or {}
    sv.armory[char] = sv.armory[char] or {}
    return sv.armory[char]
end

local function TitleName()
    local index = GetCurrentTitleIndex()
    if index == nil or index == 0 then return "" end
    return GetTitle(index) or ""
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
local function Snapshot()
    local sv = QOL.SV()
    local look = { collectibles = {}, randomMount = GetRandomMountType(PLAYER) }
    for _, kind in ipairs(KINDS) do
        look.collectibles[kind.type] = GetActiveCollectibleByType(kind.type, PLAYER) or 0
    end
    if sv.armoryTitle then look.title = TitleName() end
    if sv.armoryRole then look.role = GetSelectedLFGRole() end
    return look
end

local function BuildName(buildIndex)
    local name = GetArmoryBuildName(buildIndex)
    if name == nil or name == "" then return "build " .. buildIndex end
    return name
end

------------------------------------------------------------------------------
-- Last loaded build (armory screen, keyboard)
------------------------------------------------------------------------------
local loadedLabel

local function Remember(buildIndex)
    local sv = QOL.SV()
    sv.armoryLastLoaded = sv.armoryLastLoaded or {}
    sv.armoryLastLoaded[GetCurrentCharacterId()] = buildIndex
end

local function RefreshLoaded()
    if not loadedLabel then return end
    local sv = QOL.SV()
    if not sv.armoryLoaded then
        loadedLabel:SetHidden(true)
        return
    end
    local buildIndex = sv.armoryLastLoaded and sv.armoryLastLoaded[GetCurrentCharacterId()]
    local text
    if buildIndex and buildIndex <= GetNumUnlockedArmoryBuilds() then
        local icon = ZO_ARMORY_MANAGER:GetBuildIcon(GetArmoryBuildIconIndex(buildIndex))
        text = "Last loaded:  " .. zo_iconFormat(icon, 24, 24) .. " " .. BuildName(buildIndex)
    else
        text = "Last loaded: none yet on this character"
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
    loadedLabel:SetFont("ZoFontHeader2")
    loadedLabel:SetColor(QOL.Theme.GOOD:UnpackRGBA())
    if divider then
        loadedLabel:SetAnchor(TOPLEFT, divider, BOTTOMLEFT, 0, 2)
    else
        loadedLabel:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 38)
    end
    loadedLabel:SetMouseEnabled(true)
    QOL.Theme.Tip(loadedLabel, "Fury's Quality of Life: the armory build you last loaded or saved on this character. The game doesn't say which build you have on, so gear or skills you changed by hand since then are not counted.")
end

local function OnArmoryShown(_, newState)
    if newState ~= SCENE_FRAGMENT_SHOWING then return end
    MakeLoaded()
    RefreshLoaded()
end

local function OnSaved(_, result, buildIndex)
    if result ~= ARMORY_BUILD_SAVE_RESULT_SUCCESS then return end
    Remember(buildIndex)
    RefreshLoaded()
    if not QOL.SV().armoryStyle then return end
    local look = Snapshot()
    Store()[buildIndex] = look
    local n = 0
    for _, id in pairs(look.collectibles) do
        if id ~= 0 then n = n + 1 end
    end
    QOL.Msg(string.format("Saved your look with %s: %d collectibles%s%s.", BuildName(buildIndex), n,
        look.title and (look.title ~= "" and (", title " .. look.title) or ", no title") or "",
        look.role and ", group role" or ""))
end

------------------------------------------------------------------------------
-- Loading
------------------------------------------------------------------------------
local NextStep

local function Data(id)
    return ZO_COLLECTIBLE_DATA_MANAGER:GetCollectibleDataById(id)
end

local function IsDone(step)
    return (GetActiveCollectibleByType(step.type, PLAYER) or 0) == step.id
end

local function Finish()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_COLLECTIBLE_UPDATED)
    if putBack > 0 then
        QOL.Msg(string.format("Put back %d collectible%s for this build.", putBack, putBack == 1 and "" or "s"))
    end
    putBack = 0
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
    if IsUnitInCombat("player") then
        Later(1000)
        return
    end
    local step = table.remove(queue, 1)
    while step and IsDone(step) do step = table.remove(queue, 1) end
    if not step then
        Finish()
        return
    end
    if step.id == 0 then
        SetCollectibleCategoryTypeToDefault(step.type, PLAYER)
    else
        local data = Data(step.id)
        if not data or not data:IsUnlocked() then
            Later(GAP_MS)   -- no longer owned: skip it
            return
        end
        if data:IsBlocked(PLAYER) then
            pending[step.type] = step.id   -- can't be used here: next zone
            Later(GAP_MS)
            return
        end
        if data:IsOnCooldown() then
            table.insert(queue, 1, step)
            Later(1000)
            return
        end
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
    Remember(buildIndex)
    RefreshLoaded()
    local sv = QOL.SV()
    if not sv.armoryStyle then return end
    local look = Store()[buildIndex]
    if not look then
        QOL.Msg(BuildName(buildIndex) .. " has no saved look yet. Save the build once to keep your look with it.")
        return
    end
    queue, pending = {}, {}
    for _, kind in ipairs(KINDS) do
        local id = look.collectibles[kind.type]
        if id ~= nil then queue[#queue + 1] = { type = kind.type, id = id } end
    end
    if look.randomMount ~= nil and GetRandomMountType(PLAYER) ~= look.randomMount then
        SetRandomMountType(look.randomMount, PLAYER)
    end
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
    Start()
end

------------------------------------------------------------------------------
-- Settings: what each build of this character saves
------------------------------------------------------------------------------
local function KindWords(kindType)
    for _, kind in ipairs(KINDS) do
        if kind.type == kindType then return kind.words end
    end
    return "?"
end

function QOL.ShowArmoryLooks()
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
            if look.title and look.title ~= "" then parts[#parts + 1] = "title " .. look.title end
            QOL.Msg(BuildName(buildIndex) .. ": " .. (#parts > 0 and table.concat(parts, ", ") or "nothing out"))
        end
    end
    if not any then QOL.Msg("No armory build of this character has a saved look yet. Save a build at the Armory to keep your look with it.") end
end

local fragmentHooked = false

function QOL.RefreshArmory()
    local sv = QOL.SV()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_ARMORY_BUILD_SAVE_RESPONSE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_ARMORY_BUILD_RESTORE_RESPONSE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
    if sv.armoryStyle or sv.armoryLoaded then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ARMORY_BUILD_SAVE_RESPONSE, OnSaved)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ARMORY_BUILD_RESTORE_RESPONSE, OnRestored)
    end
    if sv.armoryStyle then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    end
    if sv.armoryLoaded and not fragmentHooked and ARMORY_KEYBOARD_FRAGMENT then
        fragmentHooked = true
        ARMORY_KEYBOARD_FRAGMENT:RegisterCallback("StateChange", OnArmoryShown)
    end
    RefreshLoaded()
end

function QOL.InitArmory()
    QOL.RefreshArmory()
end
