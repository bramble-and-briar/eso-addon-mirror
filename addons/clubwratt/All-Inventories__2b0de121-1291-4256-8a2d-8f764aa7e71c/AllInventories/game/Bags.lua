-- Bags: the game's bags and slots, read as numbers, links and the class a record keeps (design sections 3, 4, 8.1).
-- Slots are the game's own numbers (from 0). Every call here is one game call or a few, named beside it.
--
--   Bags.BACKPACK, WORN, BANK, SUBSCRIBER_BANK, VAULT     bag ids;  Bags.STORAGE = { the ten housing storage bags }
--   Bags.Size(bag)                          GetBagSize
--   Bags.Next(bag, slot, size) -> slot | nil  the slot after `slot` (nil: the first): every slot below size, or the
--                                           Furnishing Vault's filled slots (GetNextFurnitureVaultSlotId)
--   Bags.SlotsAreIds(bag) -> true|false     the Furnishing Vault: its slots are the game's slot ids, from
--                                           GetNextFurnitureVaultSlotId, the family whose Craft Bag slots are item
--                                           ids (commoninventoryfunctions.lua:34-40), so sparse and of any size; every
--                                           other bag read here is sized, slots 0 to GetBagSize - 1
--                                           (ZO_GetNextBagSlotIndex, commoninventoryfunctions.lua:1-25)
--   Bags.Numbers(bag, slot) -> itemId, count  GetItemId, GetSlotStackSize: two calls; 0, 0 for an empty slot
--   Bags.Link(bag, slot) -> link            GetItemLink, as the game gives it
--   Bags.Class(bag, slot) -> itemType, equipType, idOnly   GetItemType, GetItemEquipType, CanItemBeVirtual or
--                                           IsItemPlaceableFurniture (design section 3: decided at capture)
--   Bags.LinkClass(link) -> itemType, equipType, idOnly    the same by link (a listing, a placed furnishing)
--   Bags.CraftBagCount(itemId)              GetSlotStackSize(BAG_VIRTUAL, itemId): the Craft Bag's slot is the id
--   Bags.ItemLinkName(link)                 GetItemLinkName
--   Bags.OnSlot(fn)                         the one slot handler: fn(bag, slot) for a slot event of an attended
--                                           bag whose reason may move an item. The four reasons that move none
--                                           (durability, charge, dye, lock) are dropped here, before anything
--                                           else is called (design 8.1; the engine's filter matches one value)
--   Bags.Attend(bag); Bags.Unattend(bag)    one registration per bag, with the engine's bag filter
--   Bags.OnFullUpdate(fn)                   EVENT_INVENTORY_FULL_UPDATE
local AI = AllInventories
local Events = AI.Events

local Bags = {}

Bags.BACKPACK, Bags.WORN, Bags.BANK, Bags.SUBSCRIBER_BANK, Bags.VAULT =
  BAG_BACKPACK, BAG_WORN, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_FURNITURE_VAULT
Bags.STORAGE = { BAG_HOUSE_BANK_ONE, BAG_HOUSE_BANK_TWO, BAG_HOUSE_BANK_THREE, BAG_HOUSE_BANK_FOUR,
  BAG_HOUSE_BANK_FIVE, BAG_HOUSE_BANK_SIX, BAG_HOUSE_BANK_SEVEN, BAG_HOUSE_BANK_EIGHT, BAG_HOUSE_BANK_NINE,
  BAG_HOUSE_BANK_TEN }

-- The reasons that move no item (ESOUIDocumentation.txt:5101-5106); the default and the armory's pass.
local STILL = {
  [INVENTORY_UPDATE_REASON_DURABILITY_CHANGE] = true, [INVENTORY_UPDATE_REASON_ITEM_CHARGE] = true,
  [INVENTORY_UPDATE_REASON_DYE_CHANGE] = true, [INVENTORY_UPDATE_REASON_PLAYER_LOCKED] = true,
}

function Bags.Size(bag)
  return GetBagSize(bag)
end

function Bags.Next(bag, slot, size)
  if bag == BAG_FURNITURE_VAULT then
    return GetNextFurnitureVaultSlotId(slot)
  end
  local nextSlot = slot and slot + 1 or 0
  if nextSlot < size then
    return nextSlot
  end
end

function Bags.SlotsAreIds(bag)
  return bag == BAG_FURNITURE_VAULT
end

function Bags.Numbers(bag, slot)
  return GetItemId(bag, slot), (GetSlotStackSize(bag, slot))
end

function Bags.Link(bag, slot)
  return GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
end

function Bags.Class(bag, slot)
  local idOnly = CanItemBeVirtual(bag, slot) or IsItemPlaceableFurniture(bag, slot)
  return (GetItemType(bag, slot)), GetItemEquipType(bag, slot), idOnly == true
end

function Bags.LinkClass(link)
  local idOnly = CanItemLinkBeVirtual(link) or IsItemLinkPlaceableFurniture(link)
  return (GetItemLinkItemType(link)), GetItemLinkEquipType(link), idOnly == true
end

function Bags.CraftBagCount(itemId)
  return (GetSlotStackSize(BAG_VIRTUAL, itemId))
end

function Bags.ItemLinkName(link)
  return GetItemLinkName(link)
end

local handler = nil

local function OnSlot(bag, slot, _, _, reason)
  if STILL[reason] then
    return
  end
  handler(bag, slot)
end

function Bags.OnSlot(fn)
  handler = fn
end

function Bags.Attend(bag)
  Events.OnBag("slot" .. bag, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, bag, OnSlot)
end

function Bags.Unattend(bag)
  Events.Off("slot" .. bag, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
end

function Bags.OnFullUpdate(fn)
  Events.On("full", EVENT_INVENTORY_FULL_UPDATE, fn)
end

AI.Bags = Bags
