-- Dungeon Queue Memory
-- Remembers the dungeons ticked in the Dungeon Finder "Specific Dungeons" list and
-- ticks them again after the game clears them (after a dungeon, a group change, a relog...).
-- Also keeps named presets of dungeon selections.

local ADDON_NAME = "DungeonQueueMemory"
local SV_NAME = "DungeonQueueMemory_SV"
local SV_VERSION = 1

local DUNGEON_ACTIVITY_TYPES = { LFG_ACTIVITY_DUNGEON, LFG_ACTIVITY_MASTER_DUNGEON }
local UNCHECK_ALL_TEXT = ZO_ColorDef:New("C5A86B"):Colorize("Uncheck all")

local finder        -- DUNGEON_FINDER_KEYBOARD
local manager       -- ZO_ACTIVITY_FINDER_ROOT_MANAGER
local accountSV     -- presets and chat setting, shared by all characters
local charSV        -- this character's remembered selection
local isApplying = false
local presetRow, presetCombo
local currentPresetName

---------------------------------------------------------------------------
-- Chat
---------------------------------------------------------------------------

local function ChatOut(fmt, ...)
    local text = select("#", ...) > 0 and string.format(fmt, ...) or fmt
    CHAT_ROUTER:AddSystemMessage("|c7fb3ff[DQM]|r " .. text)
end

-- Info messages; muted with /dqm.
local function Info(fmt, ...)
    if accountSV.chatMessages then
        ChatOut(fmt, ...)
    end
end

-- Warnings always show, so a button never seems to do nothing.
local Warn = ChatOut

---------------------------------------------------------------------------
-- Selection helpers
---------------------------------------------------------------------------

local function ForEachDungeonLocation(fn)
    for _, activityType in ipairs(DUNGEON_ACTIVITY_TYPES) do
        local locations = manager:GetLocationsData(activityType)
        if locations then
            for _, location in ipairs(locations) do
                fn(location)
            end
        end
    end
end

local function IsDungeonLocation(location)
    local activityType = location:GetActivityType()
    return activityType == LFG_ACTIVITY_DUNGEON or activityType == LFG_ACTIVITY_MASTER_DUNGEON
end

-- The ticked dungeons right now, as { [activityId] = true }, and how many.
local function GetCurrentSelection()
    local set, count = {}, 0
    ForEachDungeonLocation(function(location)
        if location:IsSelected() then
            set[location:GetId()] = true
            count = count + 1
        end
    end)
    return set, count
end

local function CopySet(set)
    local copy = {}
    for id in pairs(set) do
        copy[id] = true
    end
    return copy
end

-- Is the Dungeon Finder open on the "Specific Dungeons" list?
local function IsSpecificListShowing()
    if not finder.fragment:IsShowing() then
        return false
    end
    local selected = finder.filterComboBox:GetSelectedItemData()
    return selected ~= nil and selected.data ~= nil and not selected.data.singular
end

-- Tick exactly the dungeons in `set`. Returns how many were locked and skipped.
local function ApplySelection(set)
    local changed, skipped = 0, 0
    isApplying = true
    ForEachDungeonLocation(function(location)
        local want = set[location:GetId()] == true
        if location:IsSelected() ~= want then
            if want and location:IsLocked() then
                skipped = skipped + 1
            else
                manager:SetLocationSelected(location, want)
                changed = changed + 1
            end
        end
    end)
    -- Redraw the checkboxes, only if something changed.
    if changed > 0 and IsSpecificListShowing() then
        finder:RefreshView()
    end
    isApplying = false
    return skipped
end

---------------------------------------------------------------------------
-- Hooks into the game's Dungeon Finder
---------------------------------------------------------------------------

local function InstallHooks()
    -- The player's clicks go through ToggleLocationSelected; the game's own
    -- clears do not, so only the player's choices are remembered.
    SecurePostHook(manager, "ToggleLocationSelected", function(_, location)
        if isApplying or not IsDungeonLocation(location) then
            return
        end
        charSV.last[location:GetId()] = location:IsSelected() or nil
    end)

    -- RefreshView runs whenever the list is drawn: opening the window, switching
    -- filters, queue status changes, after the game clears selections, etc.
    SecurePostHook(finder, "RefreshView", function()
        if isApplying then
            return
        end
        local showingSpecific = IsSpecificListShowing()
        presetRow:SetHidden(not showingSpecific)
        if showingSpecific
            and next(charSV.last)
            and not IsCurrentlySearchingForGroup()
            and not manager:IsAnyLocationSelected() then
            ApplySelection(charSV.last)
        end
    end)
end

---------------------------------------------------------------------------
-- Presets
---------------------------------------------------------------------------

local function FindPresetName(name)
    local wanted = zo_strlower(name)
    for existing in pairs(accountSV.presets) do
        if zo_strlower(existing) == wanted then
            return existing
        end
    end
end

local function UpdateComboText()
    if currentPresetName then
        presetCombo:SetSelectedItemText(currentPresetName)
    else
        presetCombo:SetSelectedItemText(next(accountSV.presets) and "Presets" or "No presets yet")
    end
end

local function LoadPreset(_, name)
    if IsCurrentlySearchingForGroup() then
        Warn("You are in the queue. Leave it first, then load a preset.")
        UpdateComboText()
        return
    end
    local set = CopySet(accountSV.presets[name])
    charSV.last = set
    currentPresetName = name
    local skipped = ApplySelection(set)
    if skipped > 0 then
        Info("Loaded \"%s\" (%d locked dungeon(s) skipped).", name, skipped)
    else
        Info("Loaded \"%s\".", name)
    end
    UpdateComboText()
end

local function UncheckAll()
    if IsCurrentlySearchingForGroup() then
        Warn("You are in the queue. Leave it first, then uncheck.")
        UpdateComboText()
        return
    end
    charSV.last = {}
    currentPresetName = nil
    ApplySelection(charSV.last)
    UpdateComboText()
end

local function RebuildCombo()
    presetCombo:ClearItems()
    presetCombo:AddItem(presetCombo:CreateItemEntry(UNCHECK_ALL_TEXT, UncheckAll), ZO_COMBOBOX_SUPPRESS_UPDATE)

    local names = {}
    for name in pairs(accountSV.presets) do
        names[#names + 1] = name
    end
    table.sort(names, function(a, b) return zo_strlower(a) < zo_strlower(b) end)
    for _, name in ipairs(names) do
        presetCombo:AddItem(presetCombo:CreateItemEntry(name, LoadPreset), ZO_COMBOBOX_SUPPRESS_UPDATE)
    end

    presetCombo:UpdateItems()
    UpdateComboText()
end

local function SavePreset(name)
    name = zo_strtrim(name or "")
    if name == "" then
        Warn("Give the preset a name.")
        return
    end
    local set, count = GetCurrentSelection()
    if count == 0 then
        Warn("Nothing is ticked, so there is nothing to save.")
        return
    end
    local existing = FindPresetName(name)
    if existing then
        accountSV.presets[existing] = nil
    end
    accountSV.presets[name] = set
    currentPresetName = name
    Info("Saved \"%s\" (%d dungeon(s)).", name, count)
    RebuildCombo()
end

local function DeletePreset(name)
    accountSV.presets[name] = nil
    if currentPresetName == name then
        currentPresetName = nil
    end
    Info("Deleted \"%s\".", name)
    RebuildCombo()
end

---------------------------------------------------------------------------
-- Dialogs
---------------------------------------------------------------------------

local SAVE_DIALOG = "DQM_SAVE_PRESET"
local DELETE_DIALOG = "DQM_DELETE_PRESET"

local function RegisterDialogs()
    ZO_Dialogs_RegisterCustomDialog(SAVE_DIALOG, {
        title = { text = "Save dungeon preset" },
        mainText = { text = "Name for the dungeons you have ticked now. Using an existing name replaces that preset." },
        editBox = { maxInputCharacters = 40, defaultText = "e.g. Pledges, Vet DLC" },
        buttons = {
            { text = SI_DIALOG_ACCEPT, callback = function(dialog) SavePreset(ZO_Dialogs_GetEditBoxText(dialog)) end },
            { text = SI_DIALOG_CANCEL },
        },
    })

    ZO_Dialogs_RegisterCustomDialog(DELETE_DIALOG, {
        title = { text = "Delete dungeon preset" },
        mainText = { text = "Delete the preset \"<<1>>\"?" },
        buttons = {
            { text = SI_DIALOG_ACCEPT, callback = function(dialog) DeletePreset(dialog.data.name) end },
            { text = SI_DIALOG_CANCEL },
        },
    })
end

local function ShowSaveDialog()
    ZO_Dialogs_ShowDialog(SAVE_DIALOG, nil, { initialEditText = currentPresetName or "" })
end

local function ShowDeleteDialog()
    if not currentPresetName then
        Warn("Pick a preset in the list first, then press Delete.")
        return
    end
    ZO_Dialogs_ShowDialog(DELETE_DIALOG, { name = currentPresetName }, { mainTextParams = { currentPresetName } })
end

---------------------------------------------------------------------------
-- UI: a row left of the game's filter dropdown, shown on Specific Dungeons
---------------------------------------------------------------------------

local function CreateButton(name, text, onClicked)
    local button = CreateControlFromVirtual(ADDON_NAME .. name, presetRow, "ZO_DefaultButton")
    button:SetText(text)
    button:SetDimensions(90, 30)
    button:SetHandler("OnClicked", onClicked)
    return button
end

local function CreatePresetUI()
    presetRow = CreateControl(ADDON_NAME .. "Row", finder.control, CT_CONTROL)
    presetRow:SetDimensions(1, 33)
    presetRow:SetAnchor(RIGHT, finder.filterControl, LEFT, -10, 0)
    presetRow:SetHidden(true)

    local comboControl = CreateControlFromVirtual(ADDON_NAME .. "Presets", presetRow, "ZO_ComboBox")
    comboControl:SetDimensions(200, 33)
    comboControl:SetAnchor(RIGHT)
    presetCombo = ZO_ComboBox_ObjectFromContainer(comboControl)
    presetCombo:SetSortsItems(false)
    presetCombo:SetFont("ZoFontWinT1")
    presetCombo:SetSpacing(4)

    local deleteButton = CreateButton("Delete", "Delete", ShowDeleteDialog)
    deleteButton:SetAnchor(RIGHT, comboControl, LEFT, -8, 0)

    local saveButton = CreateButton("Save", "Save", ShowSaveDialog)
    saveButton:SetAnchor(RIGHT, deleteButton, LEFT, -4, 0)

    RebuildCombo()
end

---------------------------------------------------------------------------
-- Startup
---------------------------------------------------------------------------

local function OnAddOnLoaded(_, addonName)
    if addonName ~= ADDON_NAME then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    accountSV = ZO_SavedVars:NewAccountWide(SV_NAME, SV_VERSION, nil, { presets = {}, chatMessages = true })
    charSV = ZO_SavedVars:NewCharacterIdSettings(SV_NAME, SV_VERSION, nil, { last = {} })

    SLASH_COMMANDS["/dqm"] = function()
        accountSV.chatMessages = not accountSV.chatMessages
        ChatOut("Chat messages are %s.", accountSV.chatMessages and "on" or "off")
    end

    finder = DUNGEON_FINDER_KEYBOARD
    manager = ZO_ACTIVITY_FINDER_ROOT_MANAGER
    if not (finder and manager) then
        return -- no keyboard Dungeon Finder (gamepad-only UI)
    end

    RegisterDialogs()
    CreatePresetUI()
    InstallHooks()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
