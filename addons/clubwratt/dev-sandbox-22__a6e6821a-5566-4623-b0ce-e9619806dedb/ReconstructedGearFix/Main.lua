-- Main.lua: entry point
local ReconstructedGearFix = ReconstructedGearFix
local JunkActions = ReconstructedGearFix.JunkActions
local Guard = ReconstructedGearFix.Log.Guard

local name = ReconstructedGearFix.name
-- The arrival frame is crowded, and add-ons share one time limit in it: the pass waits until it is over.
local PASS_AFTER_ARRIVAL_MS = 3000

EVENT_MANAGER:RegisterForEvent(name, EVENT_ADD_ON_LOADED, function(_eventId, addonName)
    if addonName ~= name then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(name, EVENT_ADD_ON_LOADED)

    EVENT_MANAGER:RegisterForEvent(name .. "_Slot", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, Guard("slot update", JunkActions.OnSlotUpdate))
    EVENT_MANAGER:AddFilterForEvent(name .. "_Slot", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    EVENT_MANAGER:RegisterForEvent(name .. "_Bank", EVENT_OPEN_BANK, Guard("bank opening", JunkActions.OnOpenBank))

    EVENT_MANAGER:RegisterForEvent(name .. "_Arrival", EVENT_PLAYER_ACTIVATED, Guard("arrival", function()
        EVENT_MANAGER:UnregisterForEvent(name .. "_Arrival", EVENT_PLAYER_ACTIVATED)
        zo_callLater(Guard("pass at UI load", function()
            JunkActions.Pass("UI load", { BAG_BACKPACK }, true)
        end), PASS_AFTER_ARRIVAL_MS)
    end))
end)
