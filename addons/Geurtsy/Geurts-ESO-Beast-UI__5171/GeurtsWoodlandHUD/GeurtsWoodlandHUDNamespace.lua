GeurtsWoodlandHUD = {}
local hud = GeurtsWoodlandHUD
hud.settingsMenu = GeurtsSettingsMenu

function hud.RegisterInventoryEvent(namespace, bag, callback, newItemsOnly)
    local registration = namespace .. "Inventory" .. bag
    EVENT_MANAGER:RegisterForEvent(registration, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, callback)
    if newItemsOnly then
        EVENT_MANAGER:AddFilterForEvent(registration, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
            REGISTER_FILTER_BAG_ID, bag, REGISTER_FILTER_IS_NEW_ITEM, true)
    else
        EVENT_MANAGER:AddFilterForEvent(registration, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, bag)
    end
end

function hud.UnregisterInventoryEvent(namespace, bag)
    EVENT_MANAGER:UnregisterForEvent(namespace .. "Inventory" .. bag, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
end
