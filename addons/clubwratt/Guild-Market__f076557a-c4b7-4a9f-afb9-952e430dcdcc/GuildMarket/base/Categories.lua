-- Categories: the Market's categories, one row each, the one table the game's answer (game/ItemInfo), the saved
-- answers (facts/Answers), the engine (Figures.CATEGORIES) and the Market's Category filter (features/market) read.
--
--   Categories.LIST       the rows, in the order the filter lists them. A row:
--       id            the engine's name and the filter's option id (a player's saved choice holds it)
--       code          the number a saved answer keeps (one digit: 1 to 89; the Market index holds its SLOT). A
--                     code is never given to another category: answers on every console hold it
--       label         the filter's words for it; a row with none is retired (below)
--       types         the game's item types (ITEMTYPE_*) the game's answer puts here
--       specialized   the game's specialized item types (SPECIALIZED_ITEMTYPE_*), which come before the types
--       filters       the inventory's tabs (ITEMFILTERTYPE_*) that place an item of no type above here
--       ownAgain      an answer of this code that says the item goes for its own quality was given before such
--                     items left it (Other's glyphs, the one such kind it held): it is asked again as a retired one is
--       was           the id of the category this one was split from (retired, or narrowed to a new id): a saved choice that leaves that id
--                     out leaves this one out (ui/Filters carries it over), and an answer still of that id shows
--                     wherever any of its parts is kept in
--     (Gear, bindable gear, companion gear and the craft bag are told by the game's other answers: ItemInfo.Ask.)
--   Categories.NAMES      the ids by code, every code from 1 to the highest (the engine's Figures.CATEGORIES)
--   Categories.RETIRED    by code: true for a retired category
--   Categories.Again(code, own)   whether an answer of that category and own flag is to be asked of the game again
--                         (capture/Answers) and replaced by its new answer: a retired category's, or ownAgain's
--   Categories.CODE       by id: the code
--   Categories.SLOT       by code: the row's slot, its number in the Market index's 4-bit field (engine/Index): 1 to
--                         15, one a category, every retired one sharing one; a category whose code is under 16 has
--                         its code (so the index of an item whose category stayed is the same). All 15 are taken: a
--                         further category needs a wider field, or the index's numbers repacked
--   Categories.BAG, Categories.OTHER   the ids where the game's answer names no row (below)
--
-- To split a category: give its row's label up (it is retired, its code stays), and add a row for each part with
-- a new code and `was` = its id.
local GM = GuildMarket

local Categories = {}

local PLANS = { "SPECIALIZED_ITEMTYPE_RECIPE_BLACKSMITHING_DIAGRAM_FURNISHING",
  "SPECIALIZED_ITEMTYPE_RECIPE_CLOTHIER_PATTERN_FURNISHING", "SPECIALIZED_ITEMTYPE_RECIPE_ENCHANTING_SCHEMATIC_FURNISHING",
  "SPECIALIZED_ITEMTYPE_RECIPE_ALCHEMY_FORMULA_FURNISHING", "SPECIALIZED_ITEMTYPE_RECIPE_PROVISIONING_DESIGN_FURNISHING",
  "SPECIALIZED_ITEMTYPE_RECIPE_WOODWORKING_BLUEPRINT_FURNISHING",
  "SPECIALIZED_ITEMTYPE_RECIPE_JEWELRYCRAFTING_SKETCH_FURNISHING" }

-- (James, 2026-12-13: "recipes should be treated separately from furnishing plans", and of the splits offered beside
-- it, consumables into potions and poisons and food and drink, glyphs and master writs on their own, style materials
-- out of the craft bag: "Those splits you mentioned are good please add them". The types are the game's own lists:
-- tradinghousecategories_shared.lua:634-643 for the plans, itemfilterutils.lua:715-905 for the rest.)
Categories.LIST = {
  { id = "furnishing", code = 1, slot = 1, label = "Furnishings", types = { "ITEMTYPE_FURNISHING" },
    filters = { "ITEMFILTERTYPE_FURNISHING" } },
  { id = "provisioning", code = 10, slot = 10, label = "Recipes", was = "recipe", types = { "ITEMTYPE_RECIPE" } },
  { id = "plan", code = 11, slot = 11, label = "Furnishing Plans", was = "recipe", specialized = PLANS },
  { id = "motif", code = 3, slot = 3, label = "Motifs", types = { "ITEMTYPE_RACIAL_STYLE_MOTIF" } },
  { id = "gear", code = 4, slot = 4, label = "Craftable Gear",
    filters = { "ITEMFILTERTYPE_WEAPONS", "ITEMFILTERTYPE_ARMOR", "ITEMFILTERTYPE_JEWELRY" } },
  { id = "setgear", code = 5, slot = 5, label = "Bindable Gear" },
  { id = "companion", code = 6, slot = 6, label = "Companion Gear" },
  { id = "glyph", code = 14, slot = 14, label = "Glyphs", was = "other",
    types = { "ITEMTYPE_GLYPH_WEAPON", "ITEMTYPE_GLYPH_ARMOR", "ITEMTYPE_GLYPH_JEWELRY" } },
  { id = "craftbag", code = 17, slot = 8, label = "Craft Bag", was = "material",
    filters = { "ITEMFILTERTYPE_CRAFTING" } },
  { id = "style", code = 16, slot = 7, label = "Style Materials", was = "material",
    types = { "ITEMTYPE_STYLE_MATERIAL", "ITEMTYPE_RAW_MATERIAL" } },
  { id = "potion", code = 12, slot = 12, label = "Potions & Poisons", was = "consumable",
    types = { "ITEMTYPE_POTION", "ITEMTYPE_POISON" } },
  { id = "food", code = 13, slot = 13, label = "Food & Drink", was = "consumable",
    types = { "ITEMTYPE_FOOD", "ITEMTYPE_DRINK" } },
  { id = "writ", code = 15, slot = 15, label = "Master Writs", was = "consumable", types = { "ITEMTYPE_MASTER_WRIT" } },
  { id = "misc", code = 9, slot = 9, label = "Other", was = "other", ownAgain = true },
  -- Retired: what answers kept before a split hold.
  { id = "recipe", code = 2, slot = 2 },        -- recipes and furnishing plans as one
  { id = "material", code = 7, slot = 2 },      -- the craft bag with its style materials
  { id = "consumable", code = 8, slot = 2 },    -- food, drink, potions, poisons, writs and the rest of the consumables' tab
}
-- Where the game's answer names no row: anything the craft bag takes (CanItemLinkBeVirtual) whose type names no
-- row, and anything else.
Categories.BAG, Categories.OTHER = "craftbag", "misc"

Categories.NAMES, Categories.RETIRED, Categories.CODE, Categories.SLOT = {}, {}, {}, {}
local OWN_AGAIN = {}
local slotted = {}
for _, row in ipairs(Categories.LIST) do
  Categories.NAMES[row.code] = row.id
  Categories.RETIRED[row.code] = row.label == nil
  Categories.CODE[row.id] = row.code
  OWN_AGAIN[row.code] = row.ownAgain
  Categories.SLOT[row.code] = row.slot
  assert(row.slot >= 1 and row.slot <= 15 and (not row.label or not slotted[row.slot]),
    "Categories: a slot out of the index's field, or two categories in one")
  slotted[row.slot] = row.label ~= nil or slotted[row.slot]
end

function Categories.Again(code, own)
  return Categories.RETIRED[code] == true or (own and OWN_AGAIN[code] == true)
end

GM.Categories = Categories
