-- Counting and locating items in the places a crafting station can use: backpack, bank and craft bag.

local NS = TrainerCore_Target
NS.Inventory = NS.Inventory or {}
local Inventory = NS.Inventory
local Core = NS.Core

-- Station-usable count, excluding house storage.
function Inventory.Count(itemId)
    return GetItemLinkInventoryCount(Core.ItemLink(itemId), INVENTORY_COUNT_BAG_OPTION_BACKPACK_AND_BANK_AND_CRAFT_BAG) or 0
end

function Inventory.Counts(ids)
    local counts = {}
    for _, id in ipairs(ids) do counts[id] = Inventory.Count(id) end
    return counts
end

local SEARCH_BAGS = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }

-- One pass over backpack and banks: { [itemId] = { bag, slot, count } } holding the largest
-- unlocked stack of each item, backpack stacks winning over bank stacks.
function Inventory.Index()
    local index = {}
    for _, bag in ipairs(SEARCH_BAGS) do
        local size = GetBagSize(bag) or 0
        for slot = 0, size - 1 do
            local id = GetItemId(bag, slot)
            if id and id ~= 0 and not IsItemPlayerLocked(bag, slot) then
                local stack = GetSlotStackSize(bag, slot) or 0
                local best = index[id]
                if stack > 0 and (not best or (best.bag ~= BAG_BACKPACK and bag == BAG_BACKPACK) or
                        (best.bag == bag and stack > best.count)) then
                    index[id] = { bag = bag, slot = slot, count = stack }
                end
            end
        end
    end
    return index
end

-- Returns bag, slot, stackSize of the stack to craft from, or nil. The craft bag holds one
-- virtual stack per item, addressed by the item id itself; it wins when it holds more.
-- Pass an index from Inventory.Index() when looking up many items.
function Inventory.FindSlot(itemId, index)
    index = index or Inventory.Index()
    local best = index[itemId]
    local bag, slot, count = nil, nil, 0
    if best then bag, slot, count = best.bag, best.slot, best.count end
    if HasCraftBagAccess() then
        local virtual = GetSlotStackSize(BAG_VIRTUAL, itemId) or 0
        if virtual > count then bag, slot, count = BAG_VIRTUAL, itemId, virtual end
    end
    if bag then return bag, slot, count end
    return nil
end

function Inventory.FreeSlots()
    return GetNumBagFreeSlots(BAG_BACKPACK) or 0
end

function Inventory.Gold()
    return GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) or 0
end
