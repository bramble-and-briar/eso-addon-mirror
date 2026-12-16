local ADDON_NAME = "HideDefaultAttributeBars"

local BAR_NAMES = { "Health", "Magicka", "Stamina" }

local function HideDefaultAttributeBars()
    for _, name in ipairs(BAR_NAMES) do
        local frame = _G["ZO_PlayerAttribute" .. name]
        if frame then
            frame:SetHidden(true)
        end
    end
end

local function OnAddOnLoaded(_, loadedAddonName)
    if loadedAddonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    -- Hide now, and again whenever the player becomes active (zoning, reloadui)
    HideDefaultAttributeBars()
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, HideDefaultAttributeBars)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
