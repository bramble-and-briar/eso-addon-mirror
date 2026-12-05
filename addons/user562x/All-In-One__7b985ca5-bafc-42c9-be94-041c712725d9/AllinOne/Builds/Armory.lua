local ME = AllinOne
local Builds = ME.Builds
local Shared = Builds.share

--------------------------------------------------
-- Armory
--------------------------------------------------
local BUTTON_NAME   = "Equip and Save to |cD65AD6All In One|r"
local CONFIRM_NAME  = "ARMORY_BUILD_RESTORE_CONFIRM_DIALOG"
local EVENT_NAME    = ME.name .. "_BuildsArmory"
local SAVE_DELAY_MS = 1000

local pending = nil
local added = {}

local function StopWatching()
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Dialog")
end

local function SaveArmoryBuild(buildIndex)
    local buildData = ZO_ARMORY_MANAGER:GetBuildDataByIndex(buildIndex)
    if not buildData or not Shared.IsOn() then return end
    local base = Shared.Trim(buildData:GetName())
    local name = base
    local count = 1
    while name:lower() == Shared.CLEAN_NAME:lower() or Shared.FindByName(name) do
        count = count + 1
        name = base .. " " .. count
    end
    Builds:SaveNew(name)
end

local function OnOperationStarted(_, operationType, buildIndex)
    if not pending then return end
    if operationType == ARMORY_BUILD_OPERATION_TYPE_RESTORE and buildIndex == pending.buildIndex then
        pending.started = true
        StopWatching()
    else
        pending = nil
        StopWatching()
    end
end

local function OnRestoreResponse(_, result, buildIndex)
    local request = pending
    pending = nil
    StopWatching()
    if not request or not request.started or buildIndex ~= request.buildIndex then return end
    if result ~= ARMORY_BUILD_RESTORE_RESULT_SUCCESS then
        Shared.Say("Your armory build didn't equip, so it wasn't saved.")
        return
    end
    EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Save", SAVE_DELAY_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Save")
        SaveArmoryBuild(buildIndex)
    end)
end

local function EquipAndSave(buildIndex)
    if not buildIndex then return end
    pending = { buildIndex = buildIndex }
    ZO_ARMORY_MANAGER:ShowBuildOperationConfirmationDialog(ARMORY_BUILD_OPERATION_TYPE_RESTORE, buildIndex)
    EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Dialog", 100, function()
        if pending and not pending.started and not ZO_Dialogs_IsShowing(CONFIRM_NAME) then
            pending = nil
            StopWatching()
        elseif not pending or pending.started then
            StopWatching()
        end
    end)
end

local function CanUse()
    return Shared.IsOn() and not ZO_ARMORY_MANAGER:IsBuildOperationInProgress()
end

local function AddButton(descriptor, keybind, getIndex, isVisible)
    if type(descriptor) ~= "table" or added[descriptor] then return end
    added[descriptor] = true
    descriptor[#descriptor + 1] = {
        keybind  = keybind,
        name     = BUTTON_NAME,
        visible  = function() return Shared.IsOn() and isVisible() end,
        enabled  = CanUse,
        callback = function() EquipAndSave(getIndex()) end,
    }
end

function Shared.AddArmoryButtons()
    local pad = rawget(_G, "ARMORY_GAMEPAD")
    if type(pad) == "table" then
        AddButton(pad.buildKeybindStripDescriptor, "UI_SHORTCUT_LEFT_STICK",
            function()
                local target = pad.buildList and pad.buildList:GetTargetData()
                return target and target.data and target.data.buildIndex
            end,
            function()
                local target = pad.buildList and pad.buildList:GetTargetData()
                return target ~= nil and not target.isNewBuildSlot
            end)
        AddButton(pad.buildDetailsKeybindStripDescriptor, "UI_SHORTCUT_LEFT_STICK",
            function() return pad.selectedBuildData and pad.selectedBuildData.buildIndex end,
            function() return pad.selectedBuildData ~= nil end)
    end
    local keyboard = rawget(_G, "ARMORY_KEYBOARD")
    if type(keyboard) == "table" then
        AddButton(keyboard.keybindStripDescriptor, "UI_SHORTCUT_QUATERNARY",
            function() return keyboard.selectedBuildIndex end,
            function() return keyboard.selectedBuildIndex ~= nil end)
    end
end

function Shared.WatchArmory()
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ARMORY_BUILD_OPERATION_STARTED, OnOperationStarted)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ARMORY_BUILD_RESTORE_RESPONSE, OnRestoreResponse)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Open", EVENT_OPEN_ARMORY_MENU, function()
        Shared.AddArmoryButtons()
    end)
    Shared.AddArmoryButtons()
end
