-- Main.lua: entry point
local LazyWritPatch = LazyWritPatch

EVENT_MANAGER:RegisterForEvent(LazyWritPatch.name, EVENT_ADD_ON_LOADED, function(_eventId, addonName)
    if addonName == LazyWritPatch.name then
        EVENT_MANAGER:UnregisterForEvent(LazyWritPatch.name, EVENT_ADD_ON_LOADED)
        LazyWritPatch.Actions.SilenceDebugText()
        LazyWritPatch.Actions.HookOncePerLoad(LazyWritPatch.name)
    end
end)
