-- MarketSearch: the trader's search the Market's filters stand for. The Filters panel (features/market/Panel.lua)
-- sets the Market's filters; this reads them as one search of the game's shape (game/TradeSearch): the words of
-- the search box, the category the Category tree's value stands for (MarketTree), and what the panel keeps beside
-- them (the filter "search": quality, price and the category's own filters, TradeSearch.Pack). It hands the
-- Market's reading what it holds a row to, and makes the search a Shopping List keeps, and back.
--
--   Search.Of(values) -> search  the search the filter values stand for: one table kept and filled again. Its
--                                category is the tree's one where one stands for it, else the whole store
--   Search.Spec(values, spec) -> narrows   fills a Market reading's spec with the tree (spec.filed, the trader's
--                                filings shown; spec.categories, what an item not yet filed goes by) and the
--                                search's own filters (spec.takes); nil each where none is set. True where the
--                                tree narrows the Market (its items not yet filed are worth asking about)
--   Search.Saved(values) -> search or nil, why   the search Save Search keeps: a copy of Of's, with the tree's value
--                                under MarketTree.KEY where no one category stands for it (the trader runs it as a
--                                search of the whole store: James, "if there's a negation, just do an all search").
--                                nil and why where it would be the whole store, which the Shopping List refuses
--   Search.Apply(search) -> values   the filter values a saved search sets on the Market (James, 2026-12-19: "it
--                                should pretty much populate all of the filters so that just those items are
--                                shown"): its words, its categories, its quality, price and filters; Deals, Fast
--                                Sellers and Scalp Candidates off and Seen at any time, which a trader's search
--                                has none of; the Buy List and the Shopping List ticks off
--   Search.ASKS_A_SESSION        2,000: links asked at most a session whether they pass a category's own filters
--                                (a trait, an enchantment: GetChoiceIndexFromItem), each 0.8 KB of the pool until
--                                the game restarts; past that a row is not held to them
--
-- A row is held to the search by the listing that stands for its item (the reading's record F, which the row
-- shows): its kind's quality, as the trader's Quality filter (exact); a gear kind's level, or champion points,
-- within the Level range (a level the add-on cannot place passes); the price of its whole stack within the
-- prices; and the category's own filters, asked of that kind's link once a session. An item with another listing
-- that would pass, and a worse one standing for it, is left out: the row shows one listing.
local GM = GuildMarket
local Log = GM.Log
local Items = GM.Items
local Answers = GM.Answers
local TradeSearch = GM.TradeSearch
local Tree = GM.MarketTree

local Search = {}

Search.ASKS_A_SESSION = 2000

local search = { NameSearch = "", Quality = 1, PriceRange = {} }
local ok, cats = {}, {}
local held = {}                 -- what Takes holds a row to, read from the search as a spec is filled
local passed, signature, asked = {}, nil, 0   -- by kind id: its filters' verdict, for the search of that signature

local function Clear(t)
  for key in pairs(t) do
    t[key] = nil
  end
end

function Search.Of(values)
  Clear(search)
  search.NameSearch, search.Quality, search.PriceRange = values.words or "", 1, {}
  local key, sub = Tree.Search(values.category)
  TradeSearch.Place(search, key or nil, sub or nil)
  TradeSearch.Unpack(values.search, search)
  return search
end

-- A gear kind's level as the Market ranks it: the level under 50, else 1,000 and the champion points; 0 for none.
local function Rank(item, kind)
  if Items.Sort(item) ~= Items.GEAR or kind > Items.Kinds(item) then
    return 0
  end
  local _, subtype, level = Items.Kind(kind)
  local rank = Answers.Rank(subtype * 51 + level)
  if rank and rank > 0 then
    return rank
  end
  return level < 50 and level or 0
end

local function Within(value, least, most)
  return (least == nil or value >= least) and (most == nil or value <= most)
end

-- The kind's verdict on the category's own filters: kept by id, asked once a session; past the most asked, true.
local function Passes(item, kind)
  local id = Items.Kind(kind)
  local kept = passed[id]
  if kept == nil and asked >= Search.ASKS_A_SESSION then
    Log.Once("market: filters asked", "ui U25", "market: %s links asked this session whether they pass a category's own "
      .. "filters, the most: rows are no longer held to them", asked)
    return true
  elseif kept == nil then
    asked = asked + 1
    local ran, takes = pcall(TradeSearch.Filters, search, Items.Link(item, kind))
    kept = ran and takes == true
    passed[id] = kept
  end
  return kept
end

local function Takes(item, F)
  if not Within(F.repTotal, held.priceLeast, held.priceMost) then
    return false
  end
  local kind = F.repKind
  local known = kind >= 1 and kind <= Items.Kinds(item)
  if held.quality and not (known and select(4, Items.Kind(kind)) == held.quality) then
    return false
  elseif held.filtered and known and not Passes(item, kind) then
    return false
  end
  local rank = held.levelLeast and known and Rank(item, kind) or 0
  if rank > 0 then
    local champion = rank > 1000
    if held.champion then
      return champion and Within(rank - 1000, held.levelLeast, held.levelMost)
    end
    return Within(champion and 50 or rank, held.levelLeast, held.levelMost)
  end
  return true
end

function Search.Spec(values, spec)
  local narrows = Tree.Present() and Tree.Filed(values.category, ok, cats)
  spec.filed, spec.categories = narrows and ok or nil, narrows and cats or nil
  spec.takes = nil
  if not TradeSearch.Present() or (values.search or "") == "" then
    return narrows
  end
  Search.Of(values)
  held.quality, held.filtered = TradeSearch.Quality(search), TradeSearch.Filtered(search)
  held.levelLeast, held.levelMost, held.champion = TradeSearch.Levels(search)
  held.priceLeast, held.priceMost = TradeSearch.Prices(search)
  local sign = tostring(values.category) .. "|" .. values.search
  if held.filtered and sign ~= signature then
    signature = sign
    Clear(passed)
  end
  spec.takes = Takes
  return narrows
end

function Search.Saved(values)
  local copy = TradeSearch.Copy(Search.Of(values))
  if Tree.Search(values.category) == false then
    copy[Tree.KEY] = values.category
  end
  if not TradeSearch.Narrows(copy) then
    return nil, "a search of every category with no words: the Shopping List takes none"
  end
  return copy, nil
end

function Search.Apply(saved)
  local values = { words = saved.NameSearch or "", category = Tree.FromSearch(saved), deals = false, fast = false,
    scalp = false, seen = "any", buyList = false, shoppingList = false }
  values.search = TradeSearch.Pack(saved)
  return values
end

GM.MarketSearch = Search
