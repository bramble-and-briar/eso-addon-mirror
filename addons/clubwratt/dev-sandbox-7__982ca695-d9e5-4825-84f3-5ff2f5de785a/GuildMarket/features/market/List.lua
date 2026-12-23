-- MarketList: the Market's rows while its Buy List tick is on: one row for each listing the player put on the
-- Buy List, in the order of the column sorted by, as the Market's own rows are. A row is the listing's place in
-- the list with a minus sign, so it is never taken for a Market row (an item's number). Its figures are read as
-- the row is worded: the item's from Figures.Of, the listing's own from Figures.Listing where the facts still hold
-- it standing; nothing is kept for a row.
--
--   List.Read(rows, sort, order) -> n
--                                 hands the table the list's rows through its handle, every one (no filter is
--                                 applied, the words neither: the tick is alone, ui/Views.lua); in the order of the
--                                 Market's column `sort` ("name": the names they show, MarketByName; another
--                                 that has a figure: that figure, as the row's cell shows it, MarketByFigure),
--                                 "up" or "down"; else the newest first
--   List.Holds(item)              true where a row handed over at the last Read is of that item
--   List.Of(row, now) -> L        one row's record, the same table at every call, good until the next:
--                                   place, item, kind, guild (the guild's id as the list keeps it), trader (the
--                                   facts' number of that guild's trader; 0 where none is on record), stack,
--                                   total, each, quality, level (the kind's, as Figures words it)
--                                   held    1 where the facts hold the item (else the name is all there is)
--                                   count   the item's standing listings
--                                   price, conf, tier   the Fair Price of the listing's own level, its
--                                           confidence and its Sells tier
--                                   stands  1 where the entry's listing still stands in the facts (Listings.Match,
--                                           SAME: its end and seller held to where the entry knows them; the nearest
--                                           end of several); then ends, put (when it
--                                           was put up), seller (its place among the trader's sellers), margin,
--                                           percent, deal (1: the rule's deal) and seen (when it was last seen
--                                           standing, Figures.Seen, as on every page) are its own
--                                 Asked twice for one row in one frame it answers from what the first made
--   List.Name(row)                the item's name as the list keeps it, a new text
--   List.GuildName(row)           the guild's name as the list keeps it, a new text
local GM = GuildMarket
local Clock = GM.Clock
local Items = GM.Items
local Listings = GM.Listings
local Saved = GM.Saved
local Traders = GM.Traders
local Sellers = GM.Sellers
local BuyList = GM.BuyList
local Figures = GM.Figures
local Evidence = GM.Evidence
local ByName = GM.MarketByName
local ByFigure = GM.MarketByFigure
local Deal = GM.Deal

local List = {}

local held = {}                 -- by item: true where a row of the last Read is of it
local handed = {}               -- scratch of a Read: the rows, in the order they are handed
local L = { row = 0, ms = -1, place = 0, item = 0, kind = 0, guild = 0, trader = 0, stack = 0, total = 0, each = 0,
  quality = 0, level = 0,
  held = 0, count = 0, price = 0, conf = 0, tier = 0, stands = 0, ends = 0, seller = 0, margin = 0, percent = 0,
  deal = 0, put = 0, seen = 0 }

local function Level(row)
  return List.Of(row, Clock.Seconds()).level
end

-- The figures of the item, where the facts hold it, and of the listing, where it still stands: those its cells show.
local function Item(field)
  return function(row)
    local L = List.Of(row, Clock.Seconds())
    return L.held == 1 and L[field] or nil
  end
end

local function Standing(value)
  return function(row)
    local L = List.Of(row, Clock.Seconds())
    return L.stands == 1 and value(L) or nil
  end
end

local SORTS = {               -- by the Market's column, the figure a row is ordered by (nil: it has none)
  conf = Item("conf"),
  count = Item("count"),
  age = Standing(function(L) return -L.put end),
  price = function(row) return List.Of(row, Clock.Seconds()).each end,
  profit = Standing(function(L) return L.margin end),
  percent = Standing(function(L) return L.percent end),
  sells = function(row)
    local L = List.Of(row, Clock.Seconds())
    return L.held == 1 and Deal.Rank(L.tier, L.deal == 1 and L.percent or 0) or nil
  end,
  seen = Standing(function(L) return L.seen end),
}

function List.Read(rows, sort, order)
  for item in pairs(held) do
    held[item] = nil
  end
  local n = 0
  for place = 1, BuyList.Count() do
    local item = BuyList.Read(place)
    if item then
      held[item] = true
      n = n + 1
      handed[n] = -place
    end
  end
  for i = #handed, n + 1, -1 do
    handed[i] = nil
  end
  if sort == "name" then
    ByName.Sort(handed, n, order == "down", List.Name, Level)
  elseif SORTS[sort] then
    ByFigure.Sort(handed, n, order ~= "up", SORTS[sort])
  end
  for i = 1, n do
    rows:Add(handed[i])
    -- A place holds another listing after a change of the list: the row's words are made anew.
    rows:Changed(handed[i])
  end
  return n
end

function List.Holds(item)
  return held[item] == true
end

function List.Name(row)
  return BuyList.Name(-row) or ""
end

function List.GuildName(row)
  return BuyList.Guild(-row) or ""
end

-- The place in the item's record of the entry's listing; nothing where it stands no more. (The entry says what it
-- knows: an end or a seller it does not is not asked for.)
local function Entry(place, item, kind, trader, stack, total)
  local ends, who = BuyList.Ends(place), BuyList.SellerNumber(place)
  local hour, seller = ends and Saved.Hours(ends) or nil, who ~= 0 and who or nil
  local best, bestGrade, bestApart = nil, nil, 0
  local i = Figures.Find(kind, trader, stack, total)
  while i do
    local itsKind, itsTrader, itsStack, itsTotal, _, itsEnds, by = Figures.Listing(i)
    local grade, apart = Listings.Match(item, kind, trader, stack, total, hour, seller,
      item, itsKind, itsTrader, itsStack, itsTotal, Saved.Hours(itsEnds), Sellers.Of(trader, by))
    if grade >= Listings.SAME and Listings.Better(grade, apart, bestGrade, bestApart) then
      best, bestGrade, bestApart = i, grade, apart
    end
    i = Figures.Find(kind, trader, stack, total, i + 1)
  end
  return best
end

-- The item's figures and the listing's own, where the facts hold them.
local function Fill(item, kind, trader, stack, total, now, place)
  if item < 1 or item > Items.Count() or Items.Sort(item) == Items.FOLDED or kind > Items.Kinds(item) then
    return
  end
  local _, _, _, quality = Items.Kind(kind)
  local F = Figures.Of(item, now)
  L.held, L.count, L.quality = 1, F.count, quality
  local level, kindQuality = Figures.Kind(kind)
  local price, conf, _, tier = Figures.Level(level, kindQuality)
  L.price, L.conf, L.tier, L.level = price, conf, tier, level
  local i = Entry(place, item, kind, trader, stack, total)
  if i then
    local _, _, _, _, _, ends, seller, margin, percent, deal = Figures.Listing(i)
    L.stands, L.ends, L.seller, L.margin, L.percent = 1, ends, seller, margin, percent
    L.deal, L.put, L.seen = deal, ends - Evidence.LISTING_S, Figures.Seen(i)
  end
end

function List.Of(row, now)
  local ms = Clock.Ms()
  if L.row == row and L.ms == ms then
    return L
  end
  local item, kind, guildId, total, stack, each = BuyList.Read(-row)
  local trader = guildId and Traders.Number(guildId) or 0
  L.row, L.ms, L.place = row, ms, -row
  L.item, L.kind, L.guild, L.trader = item or 0, kind or 0, guildId or 0, trader
  L.total, L.stack, L.each = total or 0, stack or 0, each or 0
  L.held, L.count, L.quality, L.price, L.conf, L.tier, L.level = 0, 0, 0, 0, 0, 0, 0
  L.stands, L.ends, L.seller, L.margin, L.percent, L.seen, L.deal, L.put = 0, 0, 0, 0, 0, 0, 0, 0
  if not item then
    return L
  end
  Fill(item, kind, trader, stack, total, now, -row)
  return L
end

GM.MarketList = List
