-- ItemReadings: the readings by item and by trader. Each is a job of rank SCREEN that fills a `Rows` holder
-- (engine/Rows.lua states the holder and the taker), is cancelled by the next reading of its caller
-- (Readings.Begin), and keeps one holder a caller, used again at every ask.
--
--   ItemReadings.Listings(caller, item, spec, changed) -> R
--       an item's standing listings at every trader. spec.sort: each (where none is named, the cheapest first),
--       margin, percent, ends, stack, trader, seen or guildOrder; spec.down: the greatest first.
--       Columns: kind, level, trader, stack, total, each, ends, seller, margin, percent, deal, why, weight, price
--       (Figures.Listing's values: the rule's verdict on each listing, against `price`, its own level's), seen
--       (Figures.Seen: when it was last seen standing) and guildOrder (its trader's place among the traders by
--       the guild's name, A first)
--   ItemReadings.Trader(caller, trader, spec, changed) -> R
--       a trader's standing listings. spec.sort: margin (where none is named, the most first unless spec.down is
--       false), percent, each, ends, stack or item.
--       Columns: item and those of Listings but trader and weight
--   ItemReadings.Sales(caller, item, changed) -> R
--       the guilds' sales of an item, the newest first. Columns: kind, guild (its id), quantity, total, each,
--       time, own (1: the player sold it), count (the sales the row holds: 1, or those of a day's sum)
--   ItemReadings.Goings(caller, item, changed) -> R
--       an item's listings found gone, the newest first. Columns: kind, level, trader, stack, total, each, time,
--       how (Evidence.WENT_*), window (seconds), clear (0 to 9), chance (0 to 1, the rule's)
--   ItemReadings.Steps(caller, item, changed) -> R
--       the steps By Price, the cheapest first. Columns: low, count, units, traders, oldest (seconds), ahead,
--       wait (hours), counted, aheadCount, marks (Depth.StepCounts'). R.width is a step's width, R.dearer the row that holds the dear ones (0 none), R.price and
--       R.conf the Fair Price of the level shown
--   ItemReadings.Guilds(caller, changed) -> R
--       the guilds' totals, a row a trader in the order of their numbers. Columns: trader, guild (its id),
--       listings, items, sellers, whole, read (when it was last read whole, and at all), lines (its whole reads
--       compared), rank, turn (a day; -1 with none), traffic (likely sold a day; -1 with none), own, district
--
-- Rows come in pieces as a reading's steps make them, in the order they are made; as the reading ends they are
-- put in the order asked and the taker is told from the first. Every figure of a row is Figures.Of's of that
-- reading: one clock stands for the whole of a reading. A reading by item spread over frames starts again when
-- the item's listings, sales or goings changed under it; a trader's makes each item whole in one step.
local GM = GuildMarket
local Clock = GM.Clock
local Runs = GM.Runs
local Work = GM.Work
local Listings = GM.Listings
local Sales = GM.Sales
local Goings = GM.Goings
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local Evidence = GM.Evidence
local Figures = GM.Figures
local Rows = GM.Rows
local Readings = GM.Readings

local ItemReadings = {}

local In = Evidence.In
local CHUNK = 64              -- rows a step makes between two looks at the clock

local COLUMNS = {
  listings = { "kind", "level", "trader", "stack", "total", "each", "ends", "seller", "margin", "percent", "deal", "why",
    "weight", "price", "seen", "guildOrder" },
  trader = { "item", "kind", "level", "stack", "total", "each", "ends", "seller", "margin", "percent", "deal", "why", "price" },
  sales = { "kind", "guild", "quantity", "total", "each", "time", "own", "count" },
  goings = { "kind", "level", "trader", "stack", "total", "each", "time", "how", "window", "clear", "chance" },
  steps = { "low", "count", "units", "traders", "oldest", "ahead", "wait", "counted", "aheadCount", "marks" },
  guilds = { "trader", "guild", "listings", "items", "sellers", "whole", "read", "lines", "rank", "turn", "traffic", "own",
    "district" },
}

-- Each trader's place among the traders by its guild's name, A first (ties by number): nameOrder[trader].
local nameOrder, byName = {}, {}

local held = { listings = {}, trader = {}, sales = {}, goings = {}, steps = {}, guilds = {} }

-- What changes when an item's facts change: the three stores' versions of its runs.
local function ItemVersion(item)
  return Listings.Version(item) + Goings.Version(item) + Runs.Version(Sales.Store(), item)
    + Runs.Version(Sales.SumStore(), item)
end

local function Step(job, deadline)
  local M = job.reading
  local R = M.R
  if M.item and ItemVersion(M.item) ~= M.version then
    M.version, M.at = ItemVersion(M.item), 1
    R.n, R.slots, R.from, R.to = 0, 0, 1, 0
  end
  if not M.fill(M, R, deadline) then
    Rows.Tell(R)
    return false
  end
  if M.sorted then
    Rows.Sort(R)
  end
  Rows.Done(R)
  return true
end

-- The caller's state for one kind of reading, made at its first ask and begun anew at each.
local function Begin(kind, caller, fill, item, down, changed)
  local M = held[kind][caller]
  if not M then
    M = { R = Rows.New(COLUMNS[kind]), list = {}, met = {}, run = 0 }
    M.job = { name = "reading: " .. kind, label = "Reading", rank = Work.SCREEN, step = Step, reading = M }
    M.R.job = M.job
    held[kind][caller] = M
  end
  M.fill, M.item, M.at, M.now, M.sorted = fill, item, 1, Clock.Seconds(), true
  M.version = item and ItemVersion(item) or 0
  Rows.Clear(M.R, down, changed)
  Readings.Begin(caller, M.job)
  return M
end

-- A row of one listing of the item last made: standing listing i.
local function ListingRow(R, i, item)
  local kind, trader, stack, total, each, ends, seller, margin, percent, deal, why, weight, level, price = Figures.Listing(i)
  local slot = Rows.Slot(R)
  R.kind[slot], R.level[slot], R.stack[slot], R.total[slot], R.each[slot] = kind, level, stack, total, each
  R.ends[slot], R.seller[slot], R.margin[slot], R.percent[slot] = ends, seller, margin, percent
  R.deal[slot], R.why[slot], R.price[slot] = deal, why, price
  if item then
    R.item[slot] = item
  else
    R.trader[slot], R.weight[slot] = trader, weight
  end
  R.tie[slot] = slot
  return slot, trader
end

local function FillListings(M, R, deadline)
  local F = Figures.Of(M.item, M.now)
  local by = R[M.by]
  while M.at <= F.listings do
    for i = M.at, M.at + CHUNK - 1 < F.listings and M.at + CHUNK - 1 or F.listings do
      local slot, trader = ListingRow(R, i, nil)
      R.seen[slot], R.guildOrder[slot] = Figures.Seen(i), nameOrder[trader] or 0
      R.sort[slot] = by[slot]
      Rows.Append(R, slot)
    end
    M.at = M.at + CHUNK
    if Clock.Ms() >= deadline and M.at <= F.listings then
      return false
    end
  end
  return true
end

local function NameBefore(a, b)
  local _, nameA = Traders.Guild(a)
  local _, nameB = Traders.Guild(b)
  nameA, nameB = nameA or "", nameB or ""
  if nameA ~= nameB then
    return nameA < nameB
  end
  return a < b
end

local function OrderNames()
  local count = Traders.Count()
  for t = 1, count do
    byName[t] = t
  end
  for t = count + 1, #byName do
    byName[t] = nil
  end
  table.sort(byName, NameBefore)
  for place = 1, count do
    nameOrder[byName[place]] = place
  end
end

function ItemReadings.Listings(caller, item, spec, changed)
  OrderNames()
  local M = Begin("listings", caller, FillListings, item, spec.down == true, changed)
  M.by = spec.sort or "each"
  if not M.R[M.by] then
    error("ItemReadings.Listings: no sort \"" .. tostring(spec.sort) .. "\"", 2)
  end
  return M.R
end

local function FillTrader(M, R, deadline)
  local by, trader = R[M.by], M.trader
  while M.at <= M.count do
    local item = M.list[M.at]
    M.at = M.at + 1
    if M.met[item] ~= M.run then
      M.met[item] = M.run
      local F = Figures.Of(item, M.now)
      for i = 1, F.listings do
        if In.listingTrader[i] == trader then
          local slot = ListingRow(R, i, item)
          R.sort[slot] = by[slot]
          Rows.Append(R, slot)
        end
      end
      if Clock.Ms() >= deadline then
        return M.at > M.count
      end
    end
  end
  return true
end

function ItemReadings.Trader(caller, trader, spec, changed)
  local sort = spec.sort or "margin"
  local M = Begin("trader", caller, FillTrader, nil, spec.down == true or (sort == "margin" and spec.down ~= false), changed)
  M.by, M.trader, M.run = sort, trader, M.run + 1
  if not M.R[M.by] then
    error("ItemReadings.Trader: no sort \"" .. tostring(spec.sort) .. "\"", 2)
  end
  M.count = Traders.Items(trader, M.list)
  return M.R
end

-- Single sales first, then the days' sums; the cursor is opened anew at each step.
local function FillSales(M, R, deadline)
  local singles = Sales.Open(M.item)
  for i = M.at, singles do
    local kind, guildId, quantity, price, time, own = Sales.Read(i)
    local slot = Rows.Slot(R)
    R.kind[slot], R.guild[slot], R.quantity[slot], R.total[slot], R.each[slot] = kind, guildId, quantity, price, price / quantity
    R.time[slot], R.own[slot], R.count[slot], R.sort[slot], R.tie[slot] = time, own and 1 or 0, 1, time, slot
    Rows.Append(R, slot)
    M.at = i + 1
    if i % CHUNK == 0 and Clock.Ms() >= deadline then
      return false
    end
  end
  for i = M.at - singles, Sales.OpenSums(M.item) do
    local kind, guildId, sales, units, gold, day = Sales.ReadSum(i)
    local slot = Rows.Slot(R)
    R.kind[slot], R.guild[slot], R.quantity[slot], R.total[slot], R.each[slot] = kind, guildId, units, gold, gold / units
    R.time[slot], R.own[slot], R.count[slot], R.sort[slot], R.tie[slot] = day, 0, sales, day, slot
    Rows.Append(R, slot)
    M.at = singles + i + 1
  end
  return true
end

function ItemReadings.Sales(caller, item, changed)
  return Begin("sales", caller, FillSales, item, true, changed).R
end

local function FillGoings(M, R)
  local F = Figures.Of(M.item, M.now)
  for i = 1, F.goings do
    local kind, trader, stack, total, each, when, how, window, clear, chance, level = Figures.Going(i)
    local slot = Rows.Slot(R)
    R.kind[slot], R.level[slot], R.trader[slot], R.stack[slot], R.total[slot], R.each[slot] = kind, level, trader, stack, total, each
    R.time[slot], R.how[slot], R.window[slot], R.clear[slot], R.chance[slot] = when, how, window, clear, chance
    R.sort[slot], R.tie[slot] = when, slot
    Rows.Append(R, slot)
  end
  return true
end

function ItemReadings.Goings(caller, item, changed)
  return Begin("goings", caller, FillGoings, item, true, changed).R
end

local function FillSteps(M, R)
  local F = Figures.Of(M.item, M.now)
  Figures.Steps()
  R.width, R.dearer, R.price, R.conf = F.stepWidth, F.stepDearer, F.price, F.conf
  for k = 1, F.steps do
    local slot = Rows.Slot(R)
    R.low[slot], R.count[slot], R.units[slot], R.traders[slot] = F.stepLow[k], F.stepCount[k], F.stepUnits[k], F.stepTraders[k]
    R.oldest[slot], R.ahead[slot], R.wait[slot] = F.stepOldest[k], F.stepAhead[k], F.stepWait[k]
    R.counted[slot], R.aheadCount[slot], R.marks[slot] = F.stepCounted[k], F.stepAheadCount[k], F.stepMarks[k]
    Rows.Append(R, slot)
  end
  return true
end

function ItemReadings.Steps(caller, item, changed)
  local M = Begin("steps", caller, FillSteps, item, false, changed)
  M.sorted = false
  return M.R
end

local function FillGuilds(M, R)
  TraderTable.At(M.now)
  local rank, turn, district, _, _, own = TraderTable.Arrays()
  for trader = 1, Traders.Count() do
    local slot = Rows.Slot(R)
    local whole, read, listings, items, sellers = Traders.Info(trader)
    R.trader[slot], R.guild[slot] = trader, (Traders.Guild(trader))
    R.listings[slot], R.items[slot], R.sellers[slot], R.whole[slot], R.read[slot] = listings, items, sellers, whole, read
    R.lines[slot], R.rank[slot], R.turn[slot] = Traders.Lines(trader), TraderTable.Rank(trader), turn[trader] or -1
    R.traffic[slot], R.own[slot], R.district[slot] = TraderTable.Traffic(trader) or -1, own[trader] or 0, district[trader] or 0
    Rows.Append(R, slot)
  end
  return true
end

function ItemReadings.Guilds(caller, changed)
  local M = Begin("guilds", caller, FillGuilds, nil, false, changed)
  M.sorted = false
  return M.R
end

GM.ItemReadings = ItemReadings
