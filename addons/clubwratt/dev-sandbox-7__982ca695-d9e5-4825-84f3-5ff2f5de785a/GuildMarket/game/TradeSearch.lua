-- TradeSearch: a trader's search as the game keeps one, read and changed away from any trader: the one file that
-- reads the game's own model of the Browse tab's choices. A search is the plain table the game's Browse tab saves
-- (ZO_TradingHouseSearch:CreateSearchTable, tradinghouse_shared.lua:402-408), which its Search History loads back and
-- the Shopping List add-on keeps on a list and runs at a trader:
--   NameSearch          the words ("" for none)                       (tradinghousenamesearchfeature_shared.lua:43)
--   SearchCategory      a category's key, "AllItems" for the whole store; SearchSubcategory its subcategory's key
--   <feature key>       each of the category's own filters: a dropdown's choice index (1 is its "all"), a level
--                       range's { min, max, champion } (tradinghousefeatures_shared.lua:39-41, 174-177)
--   Quality             its choice index (1: any)                     PriceRange  { min, max }, either nil for none
-- The game builds what each choice means at UI load, trader or not (tradinghousecategories_shared.lua:271-277,
-- tradinghousefeatures_shared.lua:300-320): ZO_TRADING_HOUSE_CATEGORY_PARAMS_LIST in the Browse tab's order, each
-- with its header, subcategories and feature keys; ZO_TRADING_HOUSE_DROPDOWN_FEATURE_PARAMS by key. Nothing here
-- makes a feature object of the game's: theirs tell the trader's own search of every change, ours stays apart.
--
--   TradeSearch.Present()              whether the game's model is there (else no search can be made here)
--   TradeSearch.FromItem(link)         the search the game's Browse tab sets from an item, words left empty (from
--                                      a search of the whole store: no words, every filter at its first): its
--                                      category and subcategory (each category's ContainsItem, in order, as
--                                      ZO_TradingHouseSearchCategoryFeature_Shared:LoadFromItem does,
--                                      tradinghousecategories_shared.lua:120-143), its filters' choices
--                                      (GetChoiceIndexFromItem, :62-69 of the features file) and its quality
--   TradeSearch.Copy(search)           a copy, tables inside too
--   TradeSearch.Rows(search, into)     the editor's rows of a search, in the Browse tab's order, into[1..n]
--                                      (emptied first; each row a table kept and filled again): { id, label,
--                                      value, kind, default }. kind "words" (typed), "number" (typed digits) or
--                                      "choice"; default: the value is the row's own first, drawn dim. Returns n
--   TradeSearch.Choices(search, id, into) -> n, current   a choice row's choices' words into[1..n], and the
--                                      place of the one chosen
--   TradeSearch.Choose(search, id, index)  sets a choice row. A new category takes its first subcategory and
--                                      the filters of its own (a filter both have keeps its choice, as the game's
--                                      feature objects keep theirs); a new header its first category
--   TradeSearch.Step(search, id, by)   the choice before (by -1) or after (1), round from the last; false on a
--                                      row that is no choice
--   TradeSearch.Type(search, id, text) a typed row's value: the words as typed, trimmed; a number's digits, held to
--                                      its range, nothing for none
--   TradeSearch.Typed(search, id)      the text a typed row opens the keyboard on
--   TradeSearch.Clear(search, id)      the row back to its first value (and the rows below it that follow it)
--   TradeSearch.Narrows(search)        whether it is narrower than the whole store: words, or a category
--   TradeSearch.Filed(link) -> text    where the game's Browse tab files the item, as a text kept by the saved
--                                      answers: the key of the first category whose own test takes it
--                                      (ContainsItem, in the order LoadFromItem reads them in), a slash, and the key
--                                      of the subcategory that test names (the category's first where it names
--                                      none): "Weapons1/WeaponType1". false where no category takes it; nil where
--                                      the game's model is not there. A fact of the item, the same for every search
--   TradeSearch.Tree() -> nodes        the Browse tab's categories as a tree, in its order, built once: a node a
--                                      header, under it a node a category (a header's own "All" category is the
--                                      header's node; a header of one category is that category), under a category
--                                      of several subcategories a node each but its first ("All"). A node:
--                                      { id, depth 1 to 3, label, parent (its place), header, key, sub, filing,
--                                      leaf }: key and sub the category and subcategory a search of that node alone
--                                      sets (nil for a header no one category stands for: Misc); filing the text a
--                                      filed item of it is kept by (TradeSearch.Filed), also on a category whose
--                                      items may be filed with no subcategory named; leaf true for a node with none
--                                      under it
--   TradeSearch.Holds(header) -> ids   the Market's categories (base/Categories) an item filed under the header may
--                                      be kept as: what the Market goes by for an item not yet filed, or filed
--                                      nowhere
--   TradeSearch.Place(search, key, sub)  sets the search's category and subcategory (the whole store for nil),
--                                      its category's own filters kept where both have them, as Choose does
--   TradeSearch.Pack(search) -> text   the search's quality, price and category's own filters as one text
--                                      ("" for none set): what the Market keeps of a search beside its words and
--                                      categories. TradeSearch.Unpack(text, search) sets them back
--   TradeSearch.Filtered(search)       whether the search sets any of its category's own filters (a trait ...)
--   TradeSearch.Filters(search, link)  whether the link passes them (each GetChoiceIndexFromItem). Its words,
--                                      quality, level and price are the caller's, for each kind and listing
--   TradeSearch.Quality(search)        the display quality asked for (ITEM_DISPLAY_QUALITY_*), nil for any
--   TradeSearch.Levels(search) -> least, most, champion   the level range asked for, nil for any: champion true
--                                      where it counts champion points
--   TradeSearch.Prices(search) -> least, most   the price range, either nil for none
--   TradeSearch.Describe(search) -> words, rest   what a saved search is shown by: its words (nil for none),
--                                      and its category, filters, quality, level and price, joined, each part
--                                      left out where it is at its first value ("Consumables / Motifs, then the
--                                      game's bullet, Legendary, a bullet, up to 5K")
--
-- The words a row is labelled by are the add-on's, English as its other words are; what a choice says is the game's.
local GM = GuildMarket
local Text = GM.Text

local TradeSearch = {}

local ALL, ALL_SUB = "AllItems", "AllSubcategories"
local DOT, DASH = " \226\128\162 ", " \226\128\148 "    -- the game's own bullet and dash (its English strings use both)
local LEVEL_TYPES = { "Any Level", "Player Level", "Champion Points" }   -- the gamepad Browse tab's three
local PRICE_MOST = 2100000000                          -- a trader's price can be no more (a listing's own limit)

local headers, byHeader, built = {}, {}, false         -- the headers in order; each header's categories in order

local function Params(key)
  return ZO_TRADING_HOUSE_CATEGORY_KEY_TO_PARAMS[key]
end

local function Build()
  if built then
    return
  end
  built = true
  local last = nil
  for _, params in ipairs(ZO_TRADING_HOUSE_CATEGORY_PARAMS_LIST) do
    local header = params:GetHeader()
    if header ~= last then
      headers[#headers + 1] = header
      byHeader[header] = {}
      last = header
    end
    local list = byHeader[header]
    list[#list + 1] = params
  end
end

function TradeSearch.Present()
  return type(rawget(_G, "ZO_TRADING_HOUSE_CATEGORY_PARAMS_LIST")) == "table"
    and type(rawget(_G, "ZO_TRADING_HOUSE_DROPDOWN_FEATURE_PARAMS")) == "table"
    and rawget(_G, "ZO_TRADING_HOUSE_CATEGORY_PARAMS_LIST")[1] ~= nil
end

local function IsLevel(key)
  return ZO_TRADING_HOUSE_FEATURE_TYPES[key] == ZO_TRADING_HOUSE_FEATURE_TYPE_LEVELRANGE
end

-- The category's own filters into the search: each kept where it holds a value already, else at its first.
local function Features(search, params)
  for _, key in params:FeatureKeyIterator() do
    if search[key] == nil then
      search[key] = IsLevel(key) and { nil, nil, false } or 1
    end
  end
end

-- Takes every filter off that the search's category does not have.
local function DropOthers(search, params)
  local own = {}
  for _, key in params:FeatureKeyIterator() do
    own[key] = true
  end
  for key in pairs(ZO_TRADING_HOUSE_FEATURE_TYPES) do
    if not own[key] and key ~= "Quality" and key ~= "SearchCategory" and key ~= "PriceRange"
      and key ~= "NameSearch" then
      search[key] = nil
    end
  end
end

local function SetCategory(search, params, subKey)
  search.SearchCategory = params:GetKey()
  search.SearchSubcategory = subKey or params:GetSubcategoryKey(1)
  DropOthers(search, params)
  Features(search, params)
end

local function New()
  local search = { NameSearch = "", Quality = 1, PriceRange = {} }
  SetCategory(search, Params(ALL))
  return search
end

function TradeSearch.FromItem(link)
  local search = New()
  for _, params in ipairs(ZO_TRADING_HOUSE_CATEGORY_PARAMS_LIST) do
    local contains, subKey = params:ContainsItem(link)
    if contains then
      SetCategory(search, params, subKey)
      break
    end
  end
  local params = Params(search.SearchCategory)
  for _, key in params:FeatureKeyIterator() do
    local dropdown = ZO_TRADING_HOUSE_DROPDOWN_FEATURE_PARAMS[key]
    if dropdown then
      search[key] = dropdown:GetChoiceIndexFromItem(link) or 1
    end
  end
  search.Quality = ZO_TRADING_HOUSE_DROPDOWN_FEATURE_PARAMS.Quality:GetChoiceIndexFromItem(link) or 1
  return search
end

function TradeSearch.Copy(search)
  local copy = {}
  for key, value in pairs(search) do
    if type(value) == "table" then
      local inner = {}
      for k, v in pairs(value) do
        inner[k] = v
      end
      value = inner
    end
    copy[key] = value
  end
  return copy
end

-- ---------------------------------------------------------------- what each row is

local function HeaderName(header)
  return GetString("SI_TRADINGHOUSECATEGORYHEADER", header)
end

-- The search's category's params (the whole store's where its key is none the game has), and its header.
local function Category(search)
  local params = Params(search.SearchCategory) or Params(ALL)
  return params, params:GetHeader()
end

local function LevelType(range)
  if range[1] == nil and range[2] == nil then
    return 1
  end
  return range[3] and 3 or 2
end

local function LevelMost(range)
  return range[3] and GetChampionPointsPlayerProgressionCap() or GetMaxLevel()
end

-- Every row's id, label and kind, in order, by calling add(id, label, kind, key) once a row.
local function EachRow(search, add)
  Build()
  local params, header = Category(search)
  add("words", "Name", "words")
  add("header", "Category", "choice")
  if #byHeader[header] > 1 then
    add("category", "Type", "choice")
  end
  if params:GetNumSubcategories() > 1 then
    add("subcategory", "Subtype", "choice")
  end
  for _, key in params:FeatureKeyIterator() do
    if IsLevel(key) then
      add("level:" .. key, "Level", "choice", key)
      if LevelType(search[key] or {}) ~= 1 then
        add("levelMin:" .. key, "Min Level", "number", key)
        add("levelMax:" .. key, "Max Level", "number", key)
      end
    else
      add("feature:" .. key, ZO_TRADING_HOUSE_DROPDOWN_FEATURE_PARAMS[key]:GetDisplayName(), "choice", key)
    end
  end
  add("quality", ZO_TRADING_HOUSE_DROPDOWN_FEATURE_PARAMS.Quality:GetDisplayName(), "choice")
  add("priceMin", "Min Price", "number")
  add("priceMax", "Max Price", "number")
end

local function KeyOf(id)
  return string.match(id, ":(.+)$")
end

-- A choice row's choices: n, the words of choice i by name(i), the place of the one chosen.
local function ChoiceList(search, id)
  Build()
  local params, header = Category(search)
  if id == "header" then
    local at = 1
    for i = 1, #headers do
      at = headers[i] == header and i or at
    end
    return #headers, function(i) return HeaderName(headers[i]) end, at
  elseif id == "category" then
    local list, at = byHeader[header], 1
    for i = 1, #list do
      at = list[i] == params and i or at
    end
    return #list, function(i) return list[i]:GetFormattedName() end, at
  elseif id == "subcategory" then
    return params:GetNumSubcategories(), function(i) return params:GetSubcategoryName(i) end,
      params:GetSubcategoryIndexForKey(search.SearchSubcategory) or 1
  elseif id == "quality" or string.find(id, "^feature:") then
    local dropdown = ZO_TRADING_HOUSE_DROPDOWN_FEATURE_PARAMS[KeyOf(id) or "Quality"]
    local key = id == "quality" and "Quality" or KeyOf(id)
    return dropdown:GetNumChoices(), function(i) return dropdown:GetChoiceDisplayName(i) end, search[key] or 1
  elseif string.find(id, "^level:") then
    return #LEVEL_TYPES, function(i) return LEVEL_TYPES[i] end, LevelType(search[KeyOf(id)] or {})
  end
  return 0, nil, 0
end

local function Price(n)
  return Text.Gold(n)
end

-- A typed row's value as the row shows it, and whether it is the row's first.
local function TypedValue(search, id)
  if id == "words" then
    local words = search.NameSearch or ""
    return words ~= "" and words or "Any", words == ""
  elseif id == "priceMin" or id == "priceMax" then
    local value = (search.PriceRange or {})[id == "priceMin" and 1 or 2]
    return value and Price(value) or "Any", value == nil
  end
  local range = search[KeyOf(id)] or {}
  if string.find(id, "^levelMin:") then
    return Text.Count(range[1] or 0), (range[1] or 0) == 0
  end
  local most = LevelMost(range)
  return Text.Count(range[2] or most), (range[2] or most) == most
end

local rowsBuilt = {}

function TradeSearch.Rows(search, into)
  local n = 0
  EachRow(search, function(id, label, kind)
    n = n + 1
    local row = rowsBuilt[n] or {}
    rowsBuilt[n] = row
    row.id, row.label, row.kind = id, label, kind
    if kind == "choice" then
      local _, name, at = ChoiceList(search, id)
      row.value, row.default = name(at), at == 1
    else
      row.value, row.default = TypedValue(search, id)
    end
    into[n] = row
  end)
  for i = #into, n + 1, -1 do
    into[i] = nil
  end
  return n
end

function TradeSearch.Choices(search, id, into)
  local n, name, at = ChoiceList(search, id)
  for i = 1, n do
    into[i] = name(i)
  end
  for i = #into, n + 1, -1 do
    into[i] = nil
  end
  return n, at
end

-- ---------------------------------------------------------------- changing a row

local function SetLevelType(search, key, kind)
  if kind == 1 then
    search[key] = { nil, nil, false }
  else
    local range = { 0, nil, kind == 3 }
    range[2] = LevelMost(range)
    search[key] = range
  end
end

function TradeSearch.Choose(search, id, index)
  Build()
  local params, header = Category(search)
  if id == "header" then
    local list = byHeader[headers[index]]
    if list and list[1] ~= params and headers[index] ~= header then
      SetCategory(search, list[1])
    end
  elseif id == "category" then
    local chosen = byHeader[header][index]
    if chosen and chosen ~= params then
      SetCategory(search, chosen)
    end
  elseif id == "subcategory" then
    search.SearchSubcategory = params:GetSubcategoryKey(index) or search.SearchSubcategory
  elseif id == "quality" then
    search.Quality = index
  elseif string.find(id, "^feature:") then
    search[KeyOf(id)] = index
  elseif string.find(id, "^level:") then
    SetLevelType(search, KeyOf(id), index)
  end
end

function TradeSearch.Step(search, id, by)
  local n, _, at = ChoiceList(search, id)
  if n < 2 then
    return false
  end
  TradeSearch.Choose(search, id, (at - 1 + by) % n + 1)
  return true
end

function TradeSearch.Typed(search, id)
  if id == "words" then
    return search.NameSearch or ""
  elseif id == "priceMin" or id == "priceMax" then
    local value = (search.PriceRange or {})[id == "priceMin" and 1 or 2]
    return value and Text.Whole(value) or ""
  end
  local range = search[KeyOf(id)] or {}
  return Text.Whole(string.find(id, "^levelMin:") and (range[1] or 0) or (range[2] or LevelMost(range)))
end

-- A number typed: the figure in it (a player may type "5,000", "12.5k" or "2m"), nothing for none.
local function Digits(text)
  local plain = string.lower(string.gsub(tostring(text or ""), ",", ""))
  local figure = tonumber(string.match(plain, "[0-9]+%.?[0-9]*") or "")
  if not figure then
    return nil
  end
  local unit = string.match(plain, "([km])%s*$")
  return math.floor(figure * (unit == "k" and 1000 or unit == "m" and 1000000 or 1) + 0.5)
end

local function Held(value, least, most)
  return math.max(least, math.min(most, value))
end

function TradeSearch.Type(search, id, text)
  if id == "words" then
    search.NameSearch = string.match(tostring(text or ""), "^%s*(.-)%s*$")
    return
  end
  local value = Digits(text)
  if id == "priceMin" or id == "priceMax" then
    local range = search.PriceRange or {}
    search.PriceRange = range
    range[id == "priceMin" and 1 or 2] = value and Held(value, 0, PRICE_MOST) or nil
    if range[1] and range[2] and range[1] > range[2] then
      range[1], range[2] = range[2], range[1]
    end
    return
  end
  local range = search[KeyOf(id)]
  if not range or LevelType(range) == 1 then
    return
  end
  local least, most = 0, LevelMost(range)
  local at = string.find(id, "^levelMin:") and 1 or 2
  range[at] = Held(value or (at == 1 and least or most), least, most)
  if range[1] > range[2] then
    range[1], range[2] = range[2], range[1]
  end
end

function TradeSearch.Clear(search, id)
  if id == "words" then
    search.NameSearch = ""
  elseif id == "priceMin" or id == "priceMax" then
    local range = search.PriceRange or {}
    search.PriceRange = range
    range[id == "priceMin" and 1 or 2] = nil
  elseif string.find(id, "^levelMin:") or string.find(id, "^levelMax:") then
    local range = search[KeyOf(id)]
    local at = string.find(id, "^levelMin:") and 1 or 2
    range[at] = at == 1 and 0 or LevelMost(range)
  else
    TradeSearch.Choose(search, id, 1)
  end
end

function TradeSearch.Narrows(search)
  return (search.NameSearch or "") ~= "" or (search.SearchCategory ~= nil and search.SearchCategory ~= ALL)
end

-- ---------------------------------------------------------------- what a search takes

-- The first category whose own test takes the link, as LoadFromItem picks it, and the key of the subcategory that
-- test names: its first where it names none, or one the category has not (its one type made its one subcategory All,
-- while its test names the type's: a bow, a restoration staff, a food or a drink recipe;
-- tradinghousecategories_shared.lua:282-285, :378, :726).
function TradeSearch.Filed(link)
  if not TradeSearch.Present() then
    return nil
  end
  for _, params in ipairs(ZO_TRADING_HOUSE_CATEGORY_PARAMS_LIST) do
    local contains, subKey = params:ContainsItem(link)
    if contains then
      local own = subKey ~= nil and params:GetSubcategoryIndexForKey(subKey) ~= nil
      return params:GetKey() .. "/" .. (own and subKey or params:GetSubcategoryKey(1))
    end
  end
  return false
end

function TradeSearch.Filtered(search)
  local params = Category(search)
  for _, key in params:FeatureKeyIterator() do
    local chosen = search[key]
    if ZO_TRADING_HOUSE_DROPDOWN_FEATURE_PARAMS[key] and type(chosen) == "number" and chosen > 1 then
      return true
    end
  end
  return false
end

function TradeSearch.Filters(search, link)
  local params = Category(search)
  for _, key in params:FeatureKeyIterator() do
    local dropdown, chosen = ZO_TRADING_HOUSE_DROPDOWN_FEATURE_PARAMS[key], search[key]
    if dropdown and type(chosen) == "number" and chosen > 1 and dropdown:GetChoiceIndexFromItem(link) ~= chosen then
      return false
    end
  end
  return true
end

function TradeSearch.Quality(search)
  local chosen = search.Quality
  if type(chosen) ~= "number" or chosen <= 1 then
    return nil
  end
  return ZO_TRADING_HOUSE_DROPDOWN_FEATURE_PARAMS.Quality:GetChoiceValue(chosen)
end

function TradeSearch.Levels(search)
  local params = Category(search)
  for _, key in params:FeatureKeyIterator() do
    local range = search[key]
    if IsLevel(key) and type(range) == "table" and LevelType(range) ~= 1 then
      return range[1] or 0, range[2] or LevelMost(range), range[3] == true
    end
  end
  return nil
end

function TradeSearch.Prices(search)
  local range = search.PriceRange or {}
  return range[1], range[2]
end

-- ---------------------------------------------------------------- the words a saved search is shown by

local function PriceWords(range)
  local least, most = range[1], range[2]
  if least and most then
    return Price(least) .. "-" .. Price(most)
  elseif most then
    return "up to " .. Price(most)
  elseif least then
    return "from " .. Price(least)
  end
  return nil
end

local function LevelWords(range)
  if LevelType(range) == 1 then
    return nil
  end
  local unit = range[3] and "CP " or "Level "
  if range[1] == range[2] then
    return unit .. Text.Count(range[1])
  end
  return unit .. Text.Count(range[1] or 0) .. "-" .. Text.Count(range[2] or LevelMost(range))
end

local parts = {}

function TradeSearch.Describe(search)
  local params = Category(search)
  for i = #parts, 1, -1 do
    parts[i] = nil
  end
  if params:GetKey() ~= ALL then
    local name, header = params:GetFormattedName(), HeaderName(params:GetHeader())
    local path = (params:IsAllItemsCategory() or header == name) and name or (header .. " / " .. name)
    local sub = params:GetSubcategoryIndexForKey(search.SearchSubcategory)
    if sub and sub ~= 1 then
      path = path .. " / " .. params:GetSubcategoryName(sub)
    end
    parts[#parts + 1] = path
  end
  for _, key in params:FeatureKeyIterator() do
    local value = search[key]
    if IsLevel(key) then
      parts[#parts + 1] = type(value) == "table" and LevelWords(value) or nil
    elseif type(value) == "number" and value ~= 1 then
      parts[#parts + 1] = ZO_TRADING_HOUSE_DROPDOWN_FEATURE_PARAMS[key]:GetChoiceDisplayName(value)
    end
  end
  if type(search.Quality) == "number" and search.Quality ~= 1 then
    parts[#parts + 1] = ZO_TRADING_HOUSE_DROPDOWN_FEATURE_PARAMS.Quality:GetChoiceDisplayName(search.Quality)
  end
  parts[#parts + 1] = PriceWords(search.PriceRange or {})
  local words = search.NameSearch ~= "" and search.NameSearch or nil
  return words, parts[1] and table.concat(parts, DOT) or (words and "" or "Every item")
end

-- ---------------------------------------------------------------- the categories as a tree

local tree = nil

-- A header's node, with the category that stands for it alone where one does.
local function HeaderNode(header, list)
  local node = { id = "#" .. tostring(header), depth = 1, label = HeaderName(header), header = header }
  if #list == 1 then
    node.key, node.sub, node.only = list[1]:GetKey(), list[1]:GetSubcategoryKey(1), list[1]
  end
  for i = 1, #list do
    if #list > 1 and list[i]:IsAllItemsCategory() then
      node.key, node.sub = list[i]:GetKey(), list[i]:GetSubcategoryKey(1)
    end
  end
  return node
end

-- A category's nodes under a parent: its own (unless the parent stands for it), then its subcategories but the first.
local function CategoryNodes(params, parent, header)
  local key, at = params:GetKey(), parent
  local first = key .. "/" .. params:GetSubcategoryKey(1)
  if tree[parent].only == params then
    tree[parent].filing = first
  else
    at = #tree + 1
    tree[at] = { id = key, depth = tree[parent].depth + 1, label = params:GetFormattedName(), parent = parent,
      header = header, key = key, sub = params:GetSubcategoryKey(1), filing = first }
  end
  for i = 2, params:GetNumSubcategories() do
    local sub = params:GetSubcategoryKey(i)
    tree[#tree + 1] = { id = key .. "/" .. sub, depth = tree[at].depth + 1, label = params:GetSubcategoryName(i),
      parent = at, header = header, key = key, sub = sub, filing = key .. "/" .. sub }
  end
end

function TradeSearch.Tree()
  if tree then
    return tree
  end
  Build()
  tree = {}
  for h = 1, #headers do
    local list = byHeader[headers[h]]
    if list[1]:GetKey() ~= ALL then
      local at = #tree + 1
      tree[at] = HeaderNode(headers[h], list)
      for i = 1, #list do
        if not (#list > 1 and list[i]:IsAllItemsCategory()) then
          CategoryNodes(list[i], at, headers[h])
        end
      end
    end
  end
  for i = 1, #tree do
    tree[i].leaf = tree[i + 1] == nil or tree[i + 1].parent ~= i
    tree[i].only = nil
  end
  return tree
end

-- The Market's categories each header's items may be kept as (base/Categories, ItemInfo.Ask's rule): weapons,
-- apparel and jewelry are the player's gear (gear, setgear), a companion's is companion, furnishings and glyphs
-- their own types; consumables the recipes, plans, motifs, potions, food, writs and the rest of that tab (misc: a
-- container), materials the craft bag and style materials, Misc the rest (misc). Misc too where an item may be one
-- not yet answered (Figures: what it stands as till then), and a retired category with its parts. A header not
-- named (one a patch of the game adds) holds any category but the gear's, furnishings' and glyphs'.
local HOLDS = {
  TRADING_HOUSE_CATEGORY_HEADER_WEAPONS = { "gear", "setgear" },
  TRADING_HOUSE_CATEGORY_HEADER_APPAREL = { "gear", "setgear" },
  TRADING_HOUSE_CATEGORY_HEADER_JEWELRY = { "gear", "setgear" },
  TRADING_HOUSE_CATEGORY_HEADER_COMPANION_EQUIPMENT = { "companion" },
  TRADING_HOUSE_CATEGORY_HEADER_FURNISHINGS = { "furnishing" },
  TRADING_HOUSE_CATEGORY_HEADER_GLYPHS = { "glyph" },
  TRADING_HOUSE_CATEGORY_HEADER_CONSUMABLES = { "provisioning", "plan", "motif", "potion", "food", "writ", "misc",
    "recipe", "consumable" },
  TRADING_HOUSE_CATEGORY_HEADER_MATERIALS = { "craftbag", "style", "material", "misc" },
  TRADING_HOUSE_CATEGORY_HEADER_MISC = { "misc" },
}
local OWN = { gear = true, setgear = true, companion = true, furnishing = true, glyph = true }
local rest = {}
for _, row in ipairs(GM.Categories.LIST) do
  if not OWN[row.id] then
    rest[#rest + 1] = row.id
  end
end

function TradeSearch.Holds(header)
  for name, ids in pairs(HOLDS) do
    if rawget(_G, name) == header then
      return ids
    end
  end
  return rest
end

function TradeSearch.Place(search, key, sub)
  local params = key and Params(key) or Params(ALL)
  SetCategory(search, params, sub and params:GetSubcategoryIndexForKey(sub) and sub or nil)
end

function TradeSearch.Pack(search)
  for i = #parts, 1, -1 do
    parts[i] = nil
  end
  local params = Category(search)
  if type(search.Quality) == "number" and search.Quality > 1 then
    parts[#parts + 1] = "Quality=" .. Text.Whole(search.Quality)
  end
  local range = search.PriceRange or {}
  if range[1] or range[2] then
    parts[#parts + 1] = "PriceRange=" .. (range[1] and Text.Whole(range[1]) or "") .. ":" .. (range[2] and Text.Whole(range[2]) or "")
  end
  for _, key in params:FeatureKeyIterator() do
    local value = search[key]
    if IsLevel(key) and type(value) == "table" and LevelType(value) ~= 1 then
      parts[#parts + 1] = key .. "=" .. Text.Whole(value[1] or 0) .. ":" .. Text.Whole(value[2] or LevelMost(value))
        .. ":" .. (value[3] and "c" or "")
    elseif type(value) == "number" and value > 1 then
      parts[#parts + 1] = key .. "=" .. Text.Whole(value)
    end
  end
  return table.concat(parts, ";")
end

function TradeSearch.Unpack(text, search)
  for key, value in string.gmatch(text or "", "([%w_]+)=([^;]*)") do
    local a, b, c = string.match(value, "^([0-9]*):([0-9]*):?(c?)$")
    if key == "PriceRange" and a then
      search.PriceRange = { tonumber(a), tonumber(b) }
    elseif a and ZO_TRADING_HOUSE_FEATURE_TYPES[key] and IsLevel(key) then
      search[key] = { tonumber(a) or 0, tonumber(b), c == "c" }
    elseif tonumber(value) and (key == "Quality" or ZO_TRADING_HOUSE_DROPDOWN_FEATURE_PARAMS[key]) then
      search[key] = tonumber(value)
    end
  end
  DropOthers(search, (Category(search)))
end

TradeSearch.DASH = DASH

GM.TradeSearch = TradeSearch
