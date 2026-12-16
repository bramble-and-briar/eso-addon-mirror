-- Categories: the screen's categories and its sources, as data. An item is filed under one category by its item
-- type (a game fact kept in its record, so filing asks the game nothing); ALL ITEMS holds every item. A source is a
-- set of the kinds of place a count is summed over.
--
--   Categories.LIST[i] = { name, icon, types }    types: the names of the game's item types filed there
--   Categories.ALL, Categories.OTHER              the indexes of ALL ITEMS and of the category for every type no
--                                                 other names
--   Categories.Of(itemType) -> index
--   Categories.SOURCES[i] = { name, kinds }       kinds: nil for every kind, else the names of the kinds summed
--   Categories.Kinds(i) -> set | nil              the source's kinds as a set of AllInventories.KIND values
local AI = AllInventories
local ItemFacts = AI.ItemFacts

local Categories = {}

local ART = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_"

Categories.LIST = {
  { name = "ALL ITEMS", icon = ART .. "all.dds" },
  { name = "WEAPONS", icon = ART .. "weapons.dds", types = { "WEAPON" } },
  { name = "APPAREL", icon = ART .. "apparel.dds", types = { "ARMOR", "COSTUME", "DISGUISE", "TABARD" } },
  { name = "CONSUMABLES", icon = ART .. "quickslot.dds", types = { "FOOD", "DRINK", "POTION", "POISON", "RECIPE",
    "RACIAL_STYLE_MOTIF", "MASTER_WRIT", "CONTAINER", "CONTAINER_CURRENCY", "CONTAINER_STACKABLE", "AVA_REPAIR",
    "GROUP_REPAIR", "CROWN_REPAIR", "TOOL", "SIEGE", "SOUL_GEM", "CROWN_ITEM", "RECALL_STONE", "CONSUMABLE_ABILITY",
    "CRAFTED_ABILITY", "CRAFTED_ABILITY_SCRIPT", "DYE_STAMP" } },
  { name = "MATERIALS", icon = ART .. "materials.dds", types = { "BLACKSMITHING_MATERIAL",
    "BLACKSMITHING_RAW_MATERIAL", "BLACKSMITHING_BOOSTER", "CLOTHIER_MATERIAL", "CLOTHIER_RAW_MATERIAL",
    "CLOTHIER_BOOSTER", "WOODWORKING_MATERIAL", "WOODWORKING_RAW_MATERIAL", "WOODWORKING_BOOSTER",
    "JEWELRYCRAFTING_MATERIAL", "JEWELRYCRAFTING_RAW_MATERIAL", "JEWELRYCRAFTING_BOOSTER",
    "JEWELRYCRAFTING_RAW_BOOSTER", "JEWELRY_TRAIT", "JEWELRY_RAW_TRAIT", "ARMOR_TRAIT", "WEAPON_TRAIT",
    "ARMOR_BOOSTER", "WEAPON_BOOSTER", "ENCHANTMENT_BOOSTER", "STYLE_MATERIAL", "RAW_MATERIAL", "REAGENT",
    "POTION_BASE", "POISON_BASE", "ENCHANTING_RUNE_ASPECT", "ENCHANTING_RUNE_ESSENCE", "ENCHANTING_RUNE_POTENCY",
    "INGREDIENT", "FLAVORING", "SPICE", "ADDITIVE", "FURNISHING_MATERIAL", "SCRIBING_INK" } },
  { name = "FURNISHINGS", icon = "EsoUI/Art/Crafting/Gamepad/gp_crafting_menuIcon_furnishings.dds",
    types = { "FURNISHING" } },
  { name = "MISCELLANEOUS", icon = ART .. "miscellaneous.dds" },
}
Categories.ALL, Categories.OTHER = 1, #Categories.LIST

Categories.SOURCES = {
  { name = "All" },
  { name = "Banked", kinds = { "BANK" } },
  { name = "Characters", kinds = { "BAG", "WORN", "CHARACTER" } },
  { name = "Storage", kinds = { "STORAGE", "VAULT", "HOUSE" } },
  { name = "Listed", kinds = { "LISTED" } },
}

local byType = nil  -- the game's item type -> category index, made at the first asking

function Categories.Of(itemType)
  if not byType then
    byType = {}
    for index, category in ipairs(Categories.LIST) do
      for _, name in ipairs(category.types or {}) do
        local itemType = ItemFacts.TYPE[name]
        if itemType then -- a type the game has since dropped files nothing
          byType[itemType] = index
        end
      end
    end
  end
  return byType[itemType] or Categories.OTHER
end

function Categories.Kinds(index)
  local source = Categories.SOURCES[index]
  if source.kinds and not source.set then
    source.set = {}
    for _, name in ipairs(source.kinds) do
      source.set[AI.KIND[name]] = true
    end
  end
  return source.set
end

AI.Categories = Categories
