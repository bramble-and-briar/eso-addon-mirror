-- Main.lua: entry point
local Addon = InstantAddOnBrowser

EVENT_MANAGER:RegisterForEvent(Addon.name, EVENT_ADD_ON_LOADED, function(_eventId, addonName)
    if addonName ~= Addon.name then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(Addon.name, EVENT_ADD_ON_LOADED)
    -- The add-on browser exists on consoles only.
    if DoesPlatformSupportModBrowser() then
        Addon.OpeningSearchActions.Install()
    end
end)
