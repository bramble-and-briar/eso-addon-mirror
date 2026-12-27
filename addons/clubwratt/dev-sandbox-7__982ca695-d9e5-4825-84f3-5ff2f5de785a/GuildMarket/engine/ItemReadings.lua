-- ItemReadings: the readings by item and by trader. Each is a job of rank SCREEN that fills a `Rows` holder
-- (engine/Rows.lua states the holder and the taker), is cancelled by the next reading of its caller
-- (Readings.Begin), and keeps one holder a caller, used again at every ask.
--
--   ItemReadings.Listings(caller, item, spec, changed) -> R
--       an item's standing listings at every trader. spec.sort: each (where none is named, the cheapest first),
--       margin, percent, ends, stack, trader, seen or guildOrder; spec.down: the greatest first.
--       Columns: kind, level, trader, stack, total, each, ends, seller, margin, percent, deal, why, weight, price
--       (Figures.Listing's values: the rule's verdict on each listing, against `price`, its own level's), seen
--       (Figures.Seen: when it was last seen standing), guildOrder (its trader's place among the traders by
--       the guild's name, A first) and unfit (engine/Relevance: 0 relevant, else why not). spec.trader: the page shows that
--       trader's listings alone, and they alone are judged so. R.judged: the judging's state (its bounds). spec.made(F) -> sort, down, where given: called in the step that has the item's
--       figures whole, before its first row, and again where the reading starts again: what a page shows of the item
--       beside its rows it takes there, since an item of thousands of facts is made over many frames and another
--       item's making may follow it at once. The sort and way it returns take the place of spec's; nothing leaves them
--   ItemReadings.Trader(caller, trader, spec, changed) -> R
--       the items a trader lists, a row an item: the listing that stands for the item there, picked as the Market
--       picks an item's (engine/rule/Deal.lua: the cheapest for one, unless another leaves more), with how many
--       listings of the item stand there. spec.sort: margin (where none is named, the most first unless spec.down
--       is false), percent, each, ends, stack, count or item. spec.pass(i, now, unfit), where given: whether standing
--       listing i of the item last made, `unfit` what engine/Relevance judged it, passes the page's filters; the row stands
--       for the best that passes, and an item with none has no row. R.all: the items with any listing there; R.tally[unfit]:
--       how many of the listings there were judged so.
--       The same trader asked again fills the holder in place (THE ROWS ON SHOW, below): until it ends, each row of the reading
--       before stands for the listing it stood for, so a page goes on showing them, and no second holder is needed
--   ItemReadings.Slot(R, item) -> slot or nothing     of a reading by trader that has ended: the item's row
--       Columns: item, count (every listing of it there), tier (the Sells tier of the row's level) and those of
--       Listings but trader, weight, seen and guildOrder
--   ItemReadings.Sales(caller, item, changed) -> R
--       the guilds' sales of an item, the newest first. Columns: kind, guild (its id), quantity, total, each,
--       time, own (1: the player sold it), count (the sales the row holds: 1, or those of a day's sum), listed
--       (when the listing a sale of his ended was put up, his journal's; 0: not known), summed (1: a day's sum,
--       its time the day's first second; 0: one sale, its time to the minute).
--       His own sales are the journal's (facts/Journal keeps them 180 days; Sales keeps 28, and a day's sum
--       keeps no seller): each is a row of its own, own 1, and Sales' record of it is left out: a single sale of
--       that guild, units, price and minute, or its share of that guild's sum of that day
--   ItemReadings.Goings(caller, item, changed, made) -> R
--       an item's listings found gone, the newest first. Columns: kind, level, trader, stack, total, each, time,
--       how (Evidence.WENT_*), window (seconds), clear (0 to 9), chance (0 to 1, the rule's), left (the hours
--       its listing had still to run as it was found gone, Goings'). made(F), where given: as spec.made of Listings
--   ItemReadings.Guilds(caller, changed) -> R
--       the guilds' totals, a row a trader in the order of their numbers. Columns: trader, guild (its id),
--       listings, items, sellers, whole, read (when it was last read whole, and at all), lines (its whole reads
--       compared), rank, turn (a day; -1 with none), traffic (sold a day by estimate, TraderTable.Sold: likely
--       sold, scaled by its district's known figures where it has them; -1 with none), scale (the scale it was
--       scaled by; 0 where it was not: an estimate as its scans make it), own, district, source (where the
--       traffic came from, TraderTable.Source: MEASURED, ATLEAST, GUESSED, or RANKED with traffic -1; 0 none)
--
--   ItemReadings.Let(caller) -> true or false
--       the caller's page was left, or needs this holder no more: its reading ends, and a holder of many rows (Rows.Heavy) is
--       let go with all that was gathered for it: true, and the caller drops it too. One of a few rows is kept for its next ask
--
-- Rows come in pieces as a reading's steps make them, in the order they are made; as the reading ends they are
-- put in the order asked and the taker is told from the first. Every figure of a row is Figures.Of's of that
-- reading: one clock stands for the whole of a reading, R.now, which its cells and filters read too. A reading by item spread over frames starts again when
-- the item's listings, sales or goings changed under it; a trader's makes each item whole in one step.
local GM = GuildMarket
local Clock = GM.Clock
local Runs = GM.Runs
local Work = GM.Work
local Listings = GM.Listings
local Sales = GM.Sales
local Goings = GM.Goings
local Saved = GM.Saved
local Items = GM.Items
local Journal = GM.Journal
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local Evidence = GM.Evidence
local Figures = GM.Figures
local Rows = GM.Rows
local Readings = GM.Readings
local Relevance = GM.Relevance

local ItemReadings = {}

local In = Evidence.In
local floor = math.floor
local RUN_S = 30 * 86400      -- a listing runs 30 days from when it was put up

local COLUMNS = {
  listings = { "kind", "level", "trader", "stack", "total", "each", "ends", "seller", "margin", "percent", "deal", "why",
    "weight", "price", "seen", "guildOrder", "unfit" },
  trader = { "item", "count", "tier", "kind", "level", "stack", "total", "each", "ends", "seller", "margin", "percent", "deal", "why",
    "price", "unfit" },
  sales = { "kind", "guild", "quantity", "total", "each", "time", "own", "count", "listed", "summed" },
  goings = { "kind", "level", "trader", "stack", "total", "each", "time", "how", "window", "clear", "chance", "left" },
  guilds = { "trader", "guild", "listings", "items", "sellers", "whole", "read", "lines", "rank", "turn", "traffic", "own",
    "district", "scale", "source" },
}

-- Each trader's place among the traders by its guild's name, A first (ties by number): nameOrder[trader].
local nameOrder, byName = {}, {}

local held = { listings = {}, trader = {}, sales = {}, goings = {}, guilds = {} }

-- What changes when an item's facts change: the three stores' versions of its runs.
local function ItemVersion(item)
  return Listings.Version(item) + Goings.Version(item) + Runs.Version(Sales.Store(), item)
    + Runs.Version(Sales.SumStore(), item)
end

local function Step(job, deadline)
  local M = job.reading
  local R = M.R
  if M.item and ItemVersion(M.item) ~= M.version then
    M.version, M.at, M.filled, M.sorted, M.judging = ItemVersion(M.item), 1, false, true, nil
    R.n, R.slots, R.from, R.to, R.sorting = 0, 0, 1, 0, false
  end
  if not M.filled then
    if not M.fill(M, R, deadline) then
      Rows.Tell(R)
      return false
    end
    M.filled = true
    if M.sorted then
      return false             -- (the sort, and the hand-over after it, begin the next step)
    end
  end
  if M.sorted then
    if not Rows.Sort(R, deadline) then
      return false
    end
    M.sorted = false
    if Clock.Ms() >= deadline then
      return false             -- (the hand-over, whose length follows the rows, begins the next step)
    end
  end
  if M.land then
    M.land(M)
  end
  Rows.Done(R)
  return true
end

-- The caller's state for one kind of reading, made at its first ask and begun anew at each.
local function Begin(kind, caller, fill, item, down, changed, made)
  local M = held[kind][caller]
  if not M then
    M = { R = Rows.New(COLUMNS[kind]), list = {}, met = {}, run = 0, judged = {}, unfit = {} }
    M.job = { name = "reading: " .. kind, label = "Reading", rank = Work.SCREEN, step = Step, reading = M }
    M.R.job = M.job
    held[kind][caller] = M
  end
  M.fill, M.item, M.at, M.now, M.sorted, M.filled, M.made = fill, item, 1, Clock.Seconds(), true, false, made
  M.version, M.judging = item and ItemVersion(item) or 0, nil
  Rows.Clear(M.R, down, changed)
  M.R.now = M.now
  Readings.Begin(caller, M.job)
  return M
end

function ItemReadings.Let(caller)
  local gone = false
  Readings.Cancel(caller)
  for _, of in pairs(held) do
    local M = of[caller]
    if M then
      M.R.changed = nil          -- (of a reading cut short: its taker's own function, which may hold another holder's rows)
    end
    if M and Rows.Heavy(M.R) then
      of[caller], gone = nil, true
      Readings.Let(caller)
    end
  end
  return gone
end

-- A row of one listing of the item last made: standing listing i, into `slot`.
local function ListingRow(R, slot, i, item)
  local kind, trader, stack, total, each, ends, seller, margin, percent, deal, why, weight, level, price = Figures.Listing(i)
  R.kind[slot], R.level[slot], R.stack[slot], R.total[slot], R.each[slot] = kind, level, stack, total, each
  R.ends[slot], R.seller[slot], R.margin[slot], R.percent[slot] = ends, seller, margin, percent
  R.deal[slot], R.why[slot], R.price[slot] = deal, why, price
  if item then
    R.item[slot] = item
  else
    R.trader[slot], R.weight[slot] = trader, weight
  end
  R.tie[slot] = slot
  return trader
end

-- The item's figures, made on until the deadline: nothing where it came first (the fill is then left as it stands, and
-- the next step asks again).
local function Made(M, item, deadline)
  local F = Figures.Of(item, M.now, deadline)
  M.job.midway = F == nil
  return F
end

-- The item's figures are whole and no row of them is made yet: the caller takes what it shows of them (`made`).
local function Tell(M, F)
  if M.at == 1 and M.made then
    return M.made(F)
  end
end

-- The listings of the item last made judged into `into` (engine/Relevance), until the deadline: false where it came first. The
-- next step goes on with it where the item's figures rest on what they did (Figures.Rests: M.facts, M.shared), and else begins
-- it again. M.judging: false where it was left half way, true once it is over, nil where it is not begun.
local function Judged(M, item, into, deadline)
  if M.judging then
    return true
  end
  local facts, shared = Figures.Rests(item, M.now)
  if M.judging == nil or facts ~= M.facts or shared ~= M.shared then
    Relevance.Begin(M.judged, M.trader, M.item ~= nil)
    M.facts, M.shared = facts, shared
  end
  while not Relevance.Piece(M.judged, into) do
    if Clock.Ms() >= deadline then
      M.judging, M.job.midway = false, true
      return false
    end
  end
  M.judging = true
  return true
end

-- The sort asked for, of the reading's columns.
local function By(M, sort)
  if not M.R[sort] then
    error("ItemReadings.Listings: no sort \"" .. tostring(sort) .. "\"", 3)
  end
  M.by = sort
end

local function FillListings(M, R, deadline)
  local F = Made(M, M.item, deadline)
  if not F then
    return false
  end
  local sort, down = Tell(M, F)
  if sort then
    By(M, sort)
    R.down = down == true
  end
  if not Judged(M, M.item, R.unfit, deadline) then      -- (a row's slot is its listing's number)
    return false
  end
  local by = R[M.by]
  while M.at <= F.listings do
    local slot = Rows.Slot(R)
    local trader = ListingRow(R, slot, M.at, nil)
    R.seen[slot], R.guildOrder[slot] = Figures.Seen(M.at), nameOrder[trader] or 0
    R.sort[slot] = by[slot]
    Rows.Append(R, slot)
    M.at = M.at + 1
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
  local M = Begin("listings", caller, FillListings, item, spec.down == true, changed, spec.made)
  By(M, spec.sort or "each")
  M.trader, M.R.judged = spec.trader, M.judged
  return M.R
end

-- THE ROWS ON SHOW of a trader's reading. A page of thousands of items is asked again while it shows them (a purchase, a scan's
-- end), for seconds on the console, and a second holder beside it would be a megabyte. So a slot the last reading ended with
-- STANDS: what a reading of the same trader makes of its item goes into it only where it is the very same listing, its figures
-- of now; an item whose best listing is another takes a slot that stands for nothing, and that one stands from the reading's
-- end on (M.moves: item, slot; slot 0: the item has no row any more). So the holder grows by the rows that changed, and a
-- reading left half way has moved no row on show. M.met[item]: the number of the reading that met the item last x SLOTS, plus
-- its slot that stands (0: none). A slot is free where it is not its item's, or the item was not met by the last reading that
-- ended (M.landed: the trader no longer lists it).
local SLOTS = 2 ^ 20

local function Stands(R, item, met)
  local slot = (met or 0) % SLOTS
  return slot > 0 and slot <= R.slots and R.item[slot] == item and slot or 0
end

function ItemReadings.Slot(R, item)
  local M = R.job.reading
  local met = M.met[item] or 0
  local slot = floor(met / SLOTS) == M.landed and Stands(R, item, met) or 0
  return slot > 0 and slot or nil
end

local function Free(M, R)
  local slot = M.free
  while slot <= R.slots do
    local met = M.met[R.item[slot]]
    if met % SLOTS ~= slot or floor(met / SLOTS) < M.landed then
      break
    end
    slot = slot + 1
  end
  M.free = slot + 1
  if slot > R.slots then
    Rows.Slot(R)
  end
  return slot
end

local function Move(M, item, slot)
  local moves, n = M.moves, M.moved
  moves[n + 1], moves[n + 2], M.moved = item, slot, n + 2
end

-- The slot for the item's listing i: the one that stands for it, else a free one.
local function SlotFor(M, R, item, i)
  local stands = M.met[item] % SLOTS
  if stands > 0 then
    local kind, _, stack, total, _, ends, seller = Figures.Listing(i)
    if R.kind[stands] == kind and R.stack[stands] == stack and R.total[stands] == total and R.ends[stands] == ends
        and R.seller[stands] == seller then
      return stands
    end
  end
  local slot = Free(M, R)
  if stands > 0 then
    Move(M, item, slot)
  else
    M.met[item] = M.met[item] + slot           -- (it has no row on show to keep)
  end
  return slot
end

local function Land(M)
  for k = 1, M.moved, 2 do
    M.met[M.moves[k]] = M.run * SLOTS + M.moves[k + 1]
  end
  M.landed = M.run
end

-- A row an item the trader lists: of its listings there, the one the Market's rule picks (Deal.Of: the cheapest for
-- one, or the one that leaves the most where that is more), and how many they are.
local function FillTrader(M, R, deadline)
  local by, trader = R[M.by], M.trader
  while M.at <= M.count do
    local item = M.list[M.at]
    local met = M.met[item] or 0
    local F = floor(met / SLOTS) ~= M.run and Made(M, item, deadline)
    if F == nil or F and not Judged(M, item, M.unfit, deadline) then
      return false
    end
    M.at, M.judging = M.at + 1, nil
    if F then
      M.met[item] = M.run * SLOTS + Stands(R, item, met)
      local count, low, best, most = 0, 0, 0, 0
      for i = 1, F.listings do
        if In.listingTrader[i] == trader then
          count = count + 1
          R.tally[M.unfit[i]] = R.tally[M.unfit[i]] + 1
        end
        if In.listingTrader[i] == trader and (not M.pass or M.pass(i, M.now, M.unfit[i])) then
          if low == 0 or In.listingEach[i] < In.listingEach[low] then
            low = i
          end
          local margin = select(8, Figures.Listing(i))
          if margin > most then
            best, most = i, margin
          end
        end
      end
      R.all = R.all + (count > 0 and 1 or 0)
      if low > 0 then
        local rep = (best > 0 and best ~= low and most > select(8, Figures.Listing(low))) and best or low
        local slot = SlotFor(M, R, item, rep)
        ListingRow(R, slot, rep, item)
        Items.Kinds(item)
        local tier = select(4, Figures.Level(R.level[slot], (select(4, Items.Kind(R.kind[slot])))))
        R.unfit[slot] = M.unfit[rep]
        R.count[slot], R.tier[slot], R.tie[slot] = count, tier, M.at      -- (of equal values, the first in the trader's list)
        R.sort[slot] = by[slot]       -- (`by` may be the count itself: after it)
        Rows.Append(R, slot)
      elseif M.met[item] % SLOTS > 0 then
        Move(M, item, 0)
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
  local before = held.trader[caller]
  local slots = before and before.trader == trader and before.R.slots or 0
  local M = Begin("trader", caller, FillTrader, nil, spec.down == true or (sort == "margin" and spec.down ~= false), changed)
  M.by, M.trader, M.run, M.pass, M.R.all, M.R.tally = sort, trader, M.run + 1, spec.pass, 0, M.tally or {}
  M.free, M.land, M.R.slots, M.moves, M.moved, M.landed = 1, Land, slots, M.moves or {}, 0, M.landed or 0
  if not M.R[M.by] then
    error("ItemReadings.Trader: no sort \"" .. tostring(spec.sort) .. "\"", 2)
  end
  M.tally = M.R.tally
  for unfit = 0, Relevance.ELSEWHERE do
    M.tally[unfit] = 0
  end
  M.count = Traders.Items(trader, M.list)
  return M.R
end

-- His own sales of the item, from the journal, into M.his by column; `used` marks each once Sales' record of it
-- is found. `listed` is when the listing each ended was put up, 0 where none is known: the earliest of his
-- listings of that guild, units and price whose 30 days hold the sale, each ending one sale, the oldest first; a
-- listing he was seen taking down ended none.
local function HisSales(M)
  local his = M.his or { guild = {}, units = {}, price = {}, time = {}, kind = {}, used = {}, listed = {}, put = {},
    putGuild = {}, putUnits = {}, putPrice = {} }
  M.his, his.n, his.lists = his, 0, 0
  local newest = Journal.Newest()
  if not newest then
    return
  end
  for day = newest, newest - Journal.DAYS, -1 do
    for i = 1, Journal.Open(day) do
      local sort, guildId, item, kind, units, price, time, taken = Journal.Read(i)
      if sort == Journal.SOLD and Items.Into(item) == M.item then
        local n = his.n + 1
        his.n, his.guild[n], his.units[n], his.price[n], his.time[n], his.used[n] = n, guildId, units, price, time, false
        his.kind[n], his.listed[n] = item == M.item and kind or 1, 0
      elseif sort == Journal.LISTED and taken == 0 and Items.Into(item) == M.item then
        local l = his.lists + 1
        his.lists, his.put[l], his.putGuild[l], his.putUnits[l], his.putPrice[l] = l, time, guildId, units, price
      end
    end
  end
  for k = his.n, 1, -1 do
    if his.kind[k] > Items.Kinds(M.item) then
      his.kind[k] = 1
    end
    for l = his.lists, 1, -1 do
      local put = his.put[l]
      if his.putUnits[l] == his.units[k] and his.putPrice[l] == his.price[k] and his.putGuild[l] == his.guild[k]
          and put <= his.time[k] and his.time[k] <= put + RUN_S then
        his.listed[k], his.putUnits[l] = put, 0      -- (a listing ends one sale)
        break
      end
    end
  end
end

local MAIL_S = 600             -- (Trades.MATCH_S: capture's, which the engine does not read)

-- Sales' record i, where it is his own, held to his sales not yet found: the nearest in time of that guild, units and price
-- (a sale booked from its mail has the mail's time, minutes from the history's), which is then marked found.
local function Mine(his, i)
  local _, guildId, units, price, time, own = Sales.Read(i)
  local best, apart = nil, MAIL_S + 1
  for k = 1, own and his.n or 0 do
    local gap = math.abs(his.time[k] - time)
    if gap < apart and not his.used[k] and his.guild[k] == guildId and his.units[k] == units and his.price[k] == price then
      best, apart = k, gap
    end
  end
  if best then
    his.used[best], his.mine[i] = true, true
  end
end

-- The first of his sales not yet found that is this single sale (`day` false: the same units, price and minute)
-- or lies in this sum (`day` true: the same day, within its units and gold), marked found; nothing where none is.
local function His(his, guildId, units, price, time, day)
  for k = 1, his.n do
    if not his.used[k] and his.guild[k] == guildId and (day and Saved.Days(his.time[k]) == Saved.Days(time)
        and his.units[k] <= units and his.price[k] <= price
        or not day and his.units[k] == units and his.price[k] == price and his.time[k] == time) then
      his.used[k] = true
      return k
    end
  end
  return nil
end

local function SaleRow(R, kind, guildId, quantity, total, time, own, count, listed, summed)
  local slot = Rows.Slot(R)
  R.kind[slot], R.guild[slot], R.quantity[slot], R.total[slot], R.each[slot] = kind, guildId, quantity, total, total / quantity
  R.time[slot], R.own[slot], R.count[slot], R.sort[slot], R.tie[slot], R.listed[slot] = time, own, count, time, slot, listed
  R.summed[slot] = summed
  Rows.Append(R, slot)
end

-- His sales first (gathered whole at the first step), then Sales' own records of them (`mine`, by record), then Sales' single
-- sales, then the days' sums, less what is his; the cursor is opened anew at each step. M.at: 1 the first step, then a place in
-- the three walks, one after the other.
local function FillSales(M, R, deadline)
  local first = M.at == 1
  if first then
    HisSales(M)
    M.his.mine = M.his.mine or {}
    for i in pairs(M.his.mine) do
      M.his.mine[i] = nil
    end
  end
  local his = M.his
  local singles = Sales.Open(M.item)
  if first then
    M.at = his.n > 0 and 2 or singles + 2         -- (none of his: none to find)
  end
  for i = M.at - 1, singles do
    Mine(his, i)
    M.at = i + 2
    if Clock.Ms() >= deadline then
      return false
    end
  end
  for i = M.at - 1 - singles, singles do
    local kind, guildId, quantity, price, time, own = Sales.Read(i)
    if not (his.mine[i] or His(his, guildId, quantity, price, time, false)) then
      SaleRow(R, kind, guildId, quantity, price, time, own and 1 or 0, 1, 0, 0)
    end
    M.at = singles + i + 2
    if Clock.Ms() >= deadline then
      return false
    end
  end
  for i = M.at - 1 - 2 * singles, Sales.OpenSums(M.item) do
    local kind, guildId, sales, units, gold, day = Sales.ReadSum(i)
    local k = His(his, guildId, units, gold, day, true)
    while k do
      sales, units, gold = sales - 1, units - his.units[k], gold - his.price[k]
      k = sales > 0 and His(his, guildId, units, gold, day, true)
    end
    if sales > 0 and units > 0 then
      SaleRow(R, kind, guildId, units, gold, day, 0, sales, 0, 1)
    end
    M.at = 2 * singles + i + 2
  end
  for k = 1, his.n do
    SaleRow(R, his.kind[k], his.guild[k], his.units[k], his.price[k], his.time[k], 1, 1, his.listed[k], 0)
  end
  return true
end

function ItemReadings.Sales(caller, item, changed)
  return Begin("sales", caller, FillSales, item, true, changed).R
end

-- `left` is read from Goings beside Figures' goings, which are Goings' of the item less any of stack 0 (`stored`: the
-- place there of the last one taken).
local function FillGoings(M, R, deadline)
  local F = Made(M, M.item, deadline)
  if not F then
    return false
  end
  Tell(M, F)
  local at = M.at > 1 and M.stored or 0
  Goings.Open(M.item)
  for i = M.at, F.goings do
    local kind, trader, stack, total, each, when, how, window, clear, chance, level = Figures.Going(i)
    local slot = Rows.Slot(R)
    repeat at = at + 1 until select(3, Goings.Read(at)) > 0
    R.left[slot] = select(7, Goings.Read(at))
    R.kind[slot], R.level[slot], R.trader[slot], R.stack[slot], R.total[slot], R.each[slot] = kind, level, trader, stack, total, each
    R.time[slot], R.how[slot], R.window[slot], R.clear[slot], R.chance[slot] = when, how, window, clear, chance
    R.sort[slot], R.tie[slot] = when, slot
    Rows.Append(R, slot)
    M.at, M.stored = i + 1, at
    if Clock.Ms() >= deadline and i < F.goings then
      return false
    end
  end
  return true
end

function ItemReadings.Goings(caller, item, changed, made)
  return Begin("goings", caller, FillGoings, item, true, changed, made).R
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
    local sold, scale = TraderTable.Sold(trader)
    R.traffic[slot], R.scale[slot], R.own[slot], R.district[slot] = sold or -1, scale or 0, own[trader] or 0, district[trader] or 0
    R.source[slot] = TraderTable.Source(trader) or 0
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
