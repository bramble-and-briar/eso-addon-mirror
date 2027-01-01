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
--                                           end of several) and is not another entry's (BuyList.Spare); then ends, put (when it
--                                           was put up), seller (its place among the trader's sellers), margin,
--                                           percent, deal (1: the rule's deal) and seen (when it was last seen
--                                           standing, Figures.Seen, as on every page) are its own
--                                   waits   1 where the item is heavy (Readings.Long) and not made yet: held and all
--                                           after it are 0 till it is. Made once, its row is worded from what that
--                                           left, and again as its facts move (MarketHeavy)
--                                 Asked twice for one row in one frame it answers from what the first made
--   List.Till(cancel) -> fn       the reading's cancel, with the making of a heavy row ended too (MarketHeavy)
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
local Readings = GM.Readings
local Heavy = GM.MarketHeavy

local List = {}

-- A Read asks the rows' figures an item at a time, whatever order the list holds them in: an item made for each row of it
-- is a frame past what the game allows (23 each of four items put on in turn: 92 makings for 4). Once READ_MS of a Read
-- have gone, a quarter of the second a frame's add-on code may hold, the items left are made behind their rows as heavy
-- ones are.
local READ_MS = 250
local held = {}                 -- by item: the last place (the oldest entry) of it at the last Read
local heads = {}                -- the first place of each item
local later = {}                -- by place: the next place of the same item
local late = {}                 -- by item: true where the last Read left it to be made behind its rows
local figures = {}              -- scratch of a Read: by row, the figure it is ordered by
local handed = {}               -- scratch of a Read: the rows, in the order they are handed
local L = { row = 0, ms = -1, place = 0, item = 0, kind = 0, guild = 0, trader = 0, stack = 0, total = 0, each = 0,
  quality = 0, level = 0,
  held = 0, count = 0, price = 0, conf = 0, tier = 0, stands = 0, ends = 0, seller = 0, margin = 0, percent = 0,
  deal = 0, put = 0, seen = 0, waits = 0 }
-- What a making leaves of a row, and what says that a row is still the same entry; and the heavy rows' records kept.
local MADE = { "held", "count", "quality", "price", "conf", "tier", "level", "stands", "ends", "seller", "margin", "percent",
  "seen", "deal", "put" }
local ENTRY = { "item", "kind", "guild", "total", "stack" }
local kept = {}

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

local was = {}                  -- those the reading before stood for
local keys = {}                 -- by place, the entry (BuyList.Key) the rows on show stand for

-- The row an entry on show has among the places of now.
local function Same(row)
  local key = was[-row]
  local place = key and BuyList.Seek(key)
  return place and -place or nil
end

local function Figure(row)
  return figures[row]
end

-- Asks valueOf of every row, an item's rows one after another, for Figure to answer by.
local function Ask(valueOf)
  local untilMs = Clock.Ms() + READ_MS
  for row in pairs(figures) do
    figures[row] = nil
  end
  for i = 1, #heads do
    local place = heads[i]
    late[BuyList.Read(place)] = Clock.Ms() >= untilMs or nil
    while place do
      figures[-place] = valueOf(-place)
      place = later[place]
    end
  end
  return Figure
end

function List.Read(rows, sort, order)
  was, keys = keys, was
  rows:Same(Same)
  for item in pairs(held) do
    held[item], late[item] = nil, nil
  end
  for i = #heads, 1, -1 do
    heads[i] = nil
  end
  local n = 0
  for place = 1, BuyList.Count() do
    local item = BuyList.Read(place)
    if item then
      if held[item] then
        later[held[item]] = place
      else
        heads[#heads + 1] = place
      end
      held[item], later[place] = place, nil
      n = n + 1
      handed[n] = -place
    end
    keys[place] = BuyList.Key(place)
  end
  for place = #keys, BuyList.Count() + 1, -1 do
    keys[place] = nil
  end
  for i = #handed, n + 1, -1 do
    handed[i] = nil
  end
  if sort == "name" then
    ByName.Sort(handed, n, order == "down", List.Name, Ask(Level))
  elseif SORTS[sort] then
    ByFigure.Sort(handed, n, order ~= "up", Ask(SORTS[sort]))
  end
  Heavy.Begin(rows)
  for i = 1, n do
    rows:Add(handed[i])
    -- A place holds another listing after a change of the list: the row's words are made anew.
    rows:Changed(handed[i])
  end
  return n
end

function List.Holds(item)
  return held[item] ~= nil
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
  if i and not BuyList.Spare(place) then
    local _, _, _, _, _, ends, seller, margin, percent, deal = Figures.Listing(i)
    L.stands, L.ends, L.seller, L.margin, L.percent = 1, ends, seller, margin, percent
    L.deal, L.put, L.seen = deal, ends - Evidence.LISTING_S, Figures.Seen(i)
  end
end

-- L is the row's: the entry as the list keeps it, and nothing made yet.
local function Entered(row, ms)
  local item, kind, guildId, total, stack, each = BuyList.Read(-row)
  local trader = guildId and Traders.Number(guildId) or 0
  L.row, L.ms, L.place = row, ms, -row
  L.item, L.kind, L.guild, L.trader = item or 0, kind or 0, guildId or 0, trader
  L.total, L.stack, L.each = total or 0, stack or 0, each or 0
  L.held, L.count, L.quality, L.price, L.conf, L.tier, L.level = 0, 0, 0, 0, 0, 0, 0
  L.stands, L.ends, L.seller, L.margin, L.percent, L.seen, L.deal, L.put, L.waits = 0, 0, 0, 0, 0, 0, 0, 0, 0
end

-- A heavy item is made (its record F): what that leaves of the row is kept. (The list may have changed since the row asked:
-- its place then holds another entry, which asks for itself.)
local function Keep(row, F)
  Entered(row, -1)
  if L.item ~= F.item then
    return
  end
  Fill(L.item, L.kind, L.trader, L.stack, L.total, F.now, -row)
  local k = kept[row] or {}
  kept[row] = k
  for i = 1, #MADE do
    k[MADE[i]] = L[MADE[i]]
  end
  for i = 1, #ENTRY do
    k[ENTRY[i]] = L[ENTRY[i]]
  end
  k.byEnds, k.bySeller = BuyList.Ends(-row), BuyList.SellerNumber(-row)
  Heavy.Keep(k, L.item, F.now)
end

-- Whether a kept record is of the entry L holds.
local function IsOf(k, row)
  for i = 1, k and #ENTRY or 0 do
    if k[ENTRY[i]] ~= L[ENTRY[i]] then
      return false
    end
  end
  return k ~= nil and k.byEnds == BuyList.Ends(-row) and k.bySeller == BuyList.SellerNumber(-row)
end

-- L's row of a heavy item from its kept record, the item wanted where that is of other facts than now's, or none is.
local function Kept(row, now)
  local k = kept[row]
  local isOf = IsOf(k, row)
  L.waits = isOf and 0 or 1
  for i = 1, isOf and #MADE or 0 do
    L[MADE[i]] = k[MADE[i]]
  end
  if not isOf or not Heavy.Fresh(k, L.item, now) then
    Heavy.Ask(L.item, row, Keep)
  end
end

List.Till = Heavy.Till

function List.Of(row, now)
  local ms = Clock.Ms()
  if L.row == row and L.ms == ms then
    return L
  end
  Entered(row, ms)
  local item = L.item
  if item >= 1 and item <= Items.Count() and (late[item] or Readings.Long(item)) then
    Kept(row, now)
  elseif item >= 1 then
    Fill(item, L.kind, L.trader, L.stack, L.total, now, -row)
  end
  return L
end

GM.MarketList = List
