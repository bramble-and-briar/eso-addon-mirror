-- ItemInfo: the game's answers about one item, asked by its link, as plain values. Asking costs: the game keeps
-- about 0.8 KB of the add-on pool for each id first asked about, until the game restarts. So nothing but
-- capture/Answers calls this, a few ids a frame, once an id in the life of the saved data; and the capture of his
-- own trades asks Named of the few links of them no item has a name for.
--
--   ItemInfo.Ask(link) -> sort, category, own, companion, piece      nothing where the game gave no answer
--       sort        "gear"  a weapon or armour of no companion: every level, quality and trait of its name is one
--                           item
--                   "apart" what goes by its key: a companion's gear, a potion, a poison, a glyph, a master writ
--                   "plain" anything else: one item for its id, whatever form its link takes
--       category    the Market's, an id of base/Categories (its types, specialized types and tabs name the game's
--                   answers for each): "furnishing", "provisioning", "plan", "motif", "gear", "setgear",
--                   "companion", "material", "consumable" or "other"
--       own         the item goes for its own quality and level (gear, potions, poisons, glyphs, writs, a
--                   companion's)
--       companion   it is a companion's gear;  piece   it is a piece of the set collection (bindable gear)
--   ItemInfo.Rank(link) -> rank        the level the link asks: 1,000 and its champion points where it asks
--                                      any, else its level; nothing where the game says neither
--   ItemInfo.Icon(id, link) -> path, known
--                                      the texture of the icon of the item of that id, asked of the game once an
--                                      id a UI load and kept; nothing where the game gives none. With no link
--                                      handed in it answers only from what is kept (known: it was asked before),
--                                      so a caller makes the link's text only for an id not yet asked. It is for
--                                      a row in sight: a first question about an id costs the pool like any
--                                      other, so at most ItemInfo.ICONS_MOST (1,500) ids are asked a UI load,
--                                      and past that an id not yet asked has no icon
--   ItemInfo.IconsAsked() -> n          how many ids Icon has asked the game about this UI load
--   ItemInfo.Named(link) -> name, quality
--                                      the name the game keeps for the link's item (as a trader's results give
--                                      it) and the quality it shows; nothing where it gives no name
--   ItemInfo.Title(name) -> text       a name as the game gives it (lower case, a grammar mark after "^") worded
--                                      as the game's own tooltips word it. It asks nothing about an item
--
-- No answer is a value: a function the game lacks, a question that throws, an id the game holds no item for (it
-- names no type) each give nothing, and the caller asks again another day. Every question is the game's own
-- public function called under pcall with no closure made.
local GM = GuildMarket

local ItemInfo = {}

local find = string.find

local GEAR_TYPES = { "ITEMTYPE_WEAPON", "ITEMTYPE_ARMOR" }
local OWN_TYPES = { "ITEMTYPE_POTION", "ITEMTYPE_POISON", "ITEMTYPE_GLYPH_WEAPON", "ITEMTYPE_GLYPH_ARMOR",
  "ITEMTYPE_GLYPH_JEWELRY", "ITEMTYPE_MASTER_WRIT" }
local gear, own, byType, bySpecialized, byFilter = nil, nil, nil, nil, nil   -- by the game's numbers, made at the
                                                                             -- first question

ItemInfo.ICONS_MOST = 1500
local icons, iconCount = {}, 0   -- by item id: the icon's texture the game gave (false: none), and how many ids

-- A table by the game's numbers of the names given (a name this client lacks is left out).
local function Numbers(names, value)
  local out = {}
  for key, name in pairs(names) do
    local number = rawget(_G, type(key) == "string" and key or name)
    if number ~= nil then
      out[number] = type(key) == "string" and name or value
    end
  end
  return out
end

-- The categories' table's names of the game's answers (a field of its rows), as a table of names to category ids.
local function Named(field)
  local out = {}
  for _, row in ipairs(GM.Categories.LIST) do
    for _, name in ipairs(row[field] or {}) do
      out[name] = row.id
    end
  end
  return out
end

local function Tables()
  if not gear then
    gear, own = Numbers(GEAR_TYPES, true), Numbers(OWN_TYPES, true)
    byType, bySpecialized, byFilter = Numbers(Named("types")), Numbers(Named("specialized")), Numbers(Named("filters"))
  end
end

-- The game's answer to one question, where it answered: the function is there and did not throw.
local function Call(name, link)
  local fn = rawget(_G, name)
  if type(fn) ~= "function" then
    return false
  end
  return pcall(fn, link)
end

local function IsLink(link)
  return type(link) == "string" and find(link, "^|H[0-9]:item:[0-9]") ~= nil
end

-- The category the inventory's tabs give: the first tab known of those the game names.
local function OfFilters(link)
  local ok, f1, f2, f3, f4, f5 = Call("GetItemLinkFilterTypeInfo", link)
  if not ok then
    return nil
  end
  return byFilter[f1] or byFilter[f2] or byFilter[f3] or byFilter[f4] or byFilter[f5] or GM.Categories.OTHER
end

function ItemInfo.Ask(link)
  if not IsLink(link) then
    return nil
  end
  Tables()
  local typed, itemType, specialized = Call("GetItemLinkItemType", link)
  if not typed or itemType == nil or itemType == rawget(_G, "ITEMTYPE_NONE") then
    return nil
  end
  local actorOk, actor = Call("GetItemLinkActorCategory", link)
  local pieceOk, piece = Call("IsItemLinkSetCollectionPiece", link)
  local virtualOk, virtual = Call("CanItemLinkBeVirtual", link)
  local filtered = OfFilters(link)
  if not (actorOk and pieceOk and virtualOk and filtered) then
    return nil
  end
  local companion = actor ~= nil and actor == rawget(_G, "GAMEPLAY_ACTOR_CATEGORY_COMPANION")
  piece = piece == true
  local isGear = gear[itemType] == true
  local goesOwn = companion or isGear or own[itemType] == true
  local sort = (companion and "apart") or (isGear and "gear") or (goesOwn and "apart") or "plain"
  local category
  if companion then
    category = "companion"
  elseif virtual == true then
    category = byType[itemType] or GM.Categories.BAG
  elseif isGear or filtered == "gear" then
    category = piece and "setgear" or "gear"
  else
    category = specialized ~= nil and bySpecialized[specialized] or byType[itemType] or filtered
  end
  return sort, category, goesOwn, companion, piece
end

function ItemInfo.Icon(id, link)
  local kept = icons[id]
  if kept ~= nil then
    return kept or nil, true
  end
  if not link or iconCount >= ItemInfo.ICONS_MOST or not IsLink(link) then
    return nil, false
  end
  local ok, path = Call("GetItemLinkIcon", link)
  kept = ok and type(path) == "string" and path ~= "" and path or false
  icons[id], iconCount = kept, iconCount + 1
  return kept or nil, true
end

function ItemInfo.IconsAsked()
  return iconCount
end

function ItemInfo.Title(name)
  if type(name) ~= "string" or name == "" then
    return name
  end
  return zo_strformat(SI_TOOLTIP_ITEM_NAME, name)
end

function ItemInfo.Named(link)
  if not IsLink(link) then
    return nil
  end
  local named, name = Call("GetItemLinkName", link)
  if not named or type(name) ~= "string" or name == "" then
    return nil
  end
  local rated, quality = Call("GetItemLinkDisplayQuality", link)
  return name, rated and type(quality) == "number" and quality or nil
end

function ItemInfo.Rank(link)
  if not IsLink(link) then
    return nil
  end
  local levelOk, level = Call("GetItemLinkRequiredLevel", link)
  local pointsOk, points = Call("GetItemLinkRequiredChampionPoints", link)
  if not (levelOk and pointsOk) or type(level) ~= "number" or type(points) ~= "number" then
    return nil
  end
  if points > 0 then
    return 1000 + points
  end
  return level > 0 and level or nil
end

GM.ItemInfo = ItemInfo
