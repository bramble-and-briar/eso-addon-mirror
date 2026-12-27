local Mud = {
    name = "Mudwatch",
    version = "0.1"
}

local function InSkywatch()
    -- Map ID 545 is "Skywatch"
    -- GetPlayerActiveSubzoneName() can be "Skywatch" or "Skywatch Wayshrine"
    return string.find(GetPlayerActiveSubzoneName(), GetMapNameById(545))
end

local function SetPreventAttackingInnocents(val)
    SetSetting(SETTING_TYPE_COMBAT, COMBAT_SETTING_PREVENT_ATTACKING_INNOCENTS, val)
end

local function AreaChange(inside)
    if not HasQuest(5838) then return end
    if inside and InSkywatch() then
        -- d(Mud.name .. ": temporarily allowing attacking innocents")
        SetPreventAttackingInnocents(0)
    else
        -- d(Mud.name .. ": prevent attacking innocents restored")
        SetPreventAttackingInnocents(1)
    end
end

local function OnPinArea(_, pinType, _, _, _, inside)
    AreaChange(inside)
end

local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(Mud.name, EVENT_PLAYER_ACTIVATED)
    AreaChange(true)
end

local function OnPlayerDeactivated()
    EVENT_MANAGER:UnregisterForEvent(Mud.name, EVENT_PLAYER_DEACTIVATED)
    -- Put it back in case you log out in Skywatch or zone elsewhere.
    SetPreventAttackingInnocents(1)
end
------------------------------------------------------------------------------
-- Add-on initialization
------------------------------------------------------------------------------


local function Initialize()
    if not GetSetting(SETTING_TYPE_COMBAT, COMBAT_SETTING_PREVENT_ATTACKING_INNOCENTS) then return end

    EVENT_MANAGER:RegisterForEvent("MudwatchPins", EVENT_PLAYER_IN_PIN_AREA_CHANGED, OnPinArea)
    EVENT_MANAGER:RegisterForEvent("MudwatchActivate", EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent("MudwatchDeactivate", EVENT_PLAYER_DEACTIVATED, OnPlayerDeactivated)

    -- Seems to trigger way too often...
    --EVENT_MANAGER:RegisterForEvent("Mudzone", EVENT_CURRENT_SUBZONE_LIST_CHANGED, OnSubzoneChanged)
end

local function OnAddonLoaded(_, AddonName)
    if AddonName ~= Mud.name then return end
    EVENT_MANAGER:UnregisterForEvent(Mud.name, EVENT_ADD_ON_LOADED)
    Initialize()
end

EVENT_MANAGER:RegisterForEvent(Mud.name, EVENT_ADD_ON_LOADED, OnAddonLoaded)
