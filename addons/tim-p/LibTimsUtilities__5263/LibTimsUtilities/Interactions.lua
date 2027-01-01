local lib = LibTimsUtilities

local interactions = {
    Bank = "bank",
    Store = "store",
    Fence = "fence",
    Inventory = "inventory",
}
lib.Interactions = interactions

-- With a gamepad, a fence and a store share one window. Only the game's events tell them apart.
local isFenceOpen = false
local EVENT_NAMESPACE = "LibTimsUtilities_Interactions"
EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_OPEN_FENCE, function() isFenceOpen = true end)
EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_CLOSE_STORE, function() isFenceOpen = false end)

-- Returns which place is open now, or nil. More answers can come later, so compare with the ones you know.
-- A guild bank gives nil. A stable shares the gamepad's store window, and gives nil as well.
function interactions.GetActive()
    if IsGuildBankOpen() then return nil end
    if IsBankOpen() then return interactions.Bank end
    if SCENE_MANAGER:IsShowing("fence_keyboard") or isFenceOpen and SCENE_MANAGER:IsShowing("gamepad_store") then
        return interactions.Fence
    end
    if GetInteractionType() == INTERACTION_VENDOR
        and (SCENE_MANAGER:IsShowing("store") or SCENE_MANAGER:IsShowing("gamepad_store")) then
        return interactions.Store
    end
    if SCENE_MANAGER:IsShowing("inventory") or SCENE_MANAGER:IsShowing("gamepad_inventory_root") then
        return interactions.Inventory
    end
    return nil
end
