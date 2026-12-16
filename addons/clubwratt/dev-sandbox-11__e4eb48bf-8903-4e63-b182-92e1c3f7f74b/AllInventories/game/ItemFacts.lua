-- ItemFacts: what the screen asks the game about an item by its link, and the game's item classes by name, which
-- the screen's categories are written in. Each call here is the game calls named beside it; the screen keeps the
-- answers by item, so an item is asked once a UI load.
--
--   ItemFacts.Name(link) -> text            GetItemLinkName, in the form the game shows it (SI_TOOLTIP_ITEM_NAME)
--   ItemFacts.Look(link) -> icon, quality   GetItemLinkIcon, GetItemLinkDisplayQuality
--   ItemFacts.Section(link, itemType, equipType) -> text   the heading the game's own Inventory files the item
--                                           under (gamepadinventory.lua:1531-1559): a furnishing's category and
--                                           subcategory, a weapon's type, an armour's weight or its slot, else the
--                                           item type
--   ItemFacts.TYPE.<NAME>                   ITEMTYPE_<NAME>
--   ItemFacts.EQUIP.<NAME>                  EQUIP_TYPE_<NAME>
local AI = AllInventories

local ItemFacts = {}

-- Filled as asked: TYPE.WEAPON reads the global ITEMTYPE_WEAPON once.
local function Enum(prefix)
  return setmetatable({}, { __index = function(t, name)
    local value = _G[prefix .. name]
    t[name] = value
    return value
  end })
end

ItemFacts.TYPE, ItemFacts.EQUIP = Enum("ITEMTYPE_"), Enum("EQUIP_TYPE_")

function ItemFacts.Name(link)
  return zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link))
end

function ItemFacts.Look(link)
  return GetItemLinkIcon(link), GetItemLinkDisplayQuality(link)
end

local function FurnitureCategory(id)
  if id and id ~= 0 then
    return (GetFurnitureCategoryInfo(id))
  end
  return ""
end

local function FurnishingSection(link)
  local dataId = GetItemLinkFurnitureDataId(link)
  if dataId == 0 then
    return nil
  end
  local categoryId, subcategoryId = GetFurnitureDataCategoryInfo(dataId)
  local category, subcategory = FurnitureCategory(categoryId), FurnitureCategory(subcategoryId)
  if category ~= "" and subcategory ~= "" and subcategory ~= category then
    return category .. " - " .. subcategory
  elseif category ~= "" then
    return category
  end
end

function ItemFacts.Section(link, itemType, equipType)
  local text = nil
  if itemType == ITEMTYPE_FURNISHING then
    text = FurnishingSection(link)
  elseif itemType == ITEMTYPE_WEAPON then
    text = GetString("SI_WEAPONTYPE", GetItemLinkWeaponType(link))
  elseif itemType == ITEMTYPE_ARMOR then
    local armorType = GetItemLinkArmorType(link)
    if armorType ~= ARMORTYPE_NONE then
      text = GetString("SI_ARMORTYPE", armorType)
    else
      text = GetString("SI_EQUIPTYPE", equipType)
    end
  end
  return zo_strformat(SI_INVENTORY_HEADER, text or GetString("SI_ITEMTYPE", itemType))
end

AI.ItemFacts = ItemFacts
