-- SurvivalMode_InventorySort.lua
-- Puts food and drink that can actually restore hunger/thirst at the TOP of the
-- gamepad inventory list. "Viable" = the meal has a valid credit (cooked,
-- bought or found) AND you still have held meals left for its category.
-- Everything else keeps the game's normal order underneath.
--
-- How: the gamepad inventory sorts its items with
-- ZO_GamepadInventory_DefaultItemSortComparator (and the item list's own
-- sortFunction). Both are wrapped once, after login, with a comparator that
-- compares "viable food first" and otherwise defers to the original. Every
-- step is pcall-guarded: if anything fails, the original order is used.
-- The keyboard/mouse inventory is not touched.

SurvivalMode = SurvivalMode or {}
local RN = SurvivalMode

local InventorySort = {}
RN.InventorySort = InventorySort

local function IsViable(data)
    if type(data) ~= "table" or data.bagId ~= BAG_BACKPACK or not data.slotIndex then return false end
    local sv = RN.SavedVars
    if not sv or sv.settings.sortViableFoodFirst == false then return false end
    if not (RN.Food and RN.Food.IsRuleActive(sv)) then return false end
    return RN.Food.IsSlotUsable(sv, data.bagId, data.slotIndex)
end

local function Wrap(original)
    return function(left, right)
        local ok, leftViable, rightViable = pcall(function() return IsViable(left), IsViable(right) end)
        if ok and leftViable ~= rightViable then return leftViable end
        return original(left, right)
    end
end

local function Apply()
    local hooked = 0
    if type(ZO_GamepadInventory_DefaultItemSortComparator) == "function" then
        ZO_GamepadInventory_DefaultItemSortComparator = Wrap(ZO_GamepadInventory_DefaultItemSortComparator)
        hooked = hooked + 1
    end
    local gi = GAMEPAD_INVENTORY
    if gi and gi.itemList and type(gi.itemList.sortFunction) == "function" then
        gi.itemList.sortFunction = Wrap(gi.itemList.sortFunction)
        hooked = hooked + 1
    end
    InventorySort.hooked = hooked
    local sv = RN.SavedVars
    if hooked == 0 and sv and sv.settings.sortViableFoodFirst ~= false then
        CHAT_SYSTEM:AddMessage("|c88CCFF[Survival Mode]|r Couldn't hook the gamepad inventory sort - usable food won't be moved to the top (the game's UI may have changed).")
    end
end

function InventorySort.Initialize()
    EVENT_MANAGER:RegisterForEvent(RN.NAME .. "_InventorySort", EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(RN.NAME .. "_InventorySort", EVENT_PLAYER_ACTIVATED)
        local ok, err = pcall(Apply)
        if not ok then
            CHAT_SYSTEM:AddMessage("|c88CCFF[Survival Mode]|r Inventory sort hook failed: " .. tostring(err))
        end
    end)
end
