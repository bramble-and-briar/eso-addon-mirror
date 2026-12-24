-- GuildItems: one guild's sales by item, the reading of a guild's Sales page (features/scans/GuildSold.lua). Sales
-- are stored by item (facts/Sales.lua, facts/Goings.lua), so this is a walk of every item's sales and goings, made
-- at each opening of the page and at each change of its Period; nothing of it is kept in the saved data, and no
-- figure anywhere reads it.
--
--   GuildItems.Sales(caller, spec, changed) -> R
--       a job of rank SCREEN, cancelled by the caller's next reading (Readings.Begin), that fills one `Rows` holder
--       kept for the caller (engine/Rows.lua states the holder and the taker). The rows come whole as the walk ends:
--       the taker orders them.
--       spec.guild    the guild's id
--       spec.since    the first second counted; 0: everything kept
--       spec.again    true where the caller's page shows the rows of its last reading and asks the same again (its guild
--                     and Period): they stand until this one ends, below
--       spec.covers   function(guildId, from, to): whether the guild's days read hold every sale of that time
--                     (capture's HistoryHeld.Covers, handed in: the engine uses nothing of capture)
--       A row an item with a sale counted or a listing gone whose fate is not known. Columns, by slot:
--         item, kind    the item, and the kind of the newest thing counted of it (for its icon and tooltip)
--         sales, units, gold   what is known sold in the period: the guild's single sales and its days' sums (a
--                       sum counts its sales, by its day's first second, as an item's Sales counts it), and each
--                       listing he bought at the guild's trader (his purchase is no record of Sales)
--         went          listings found gone at the guild's trader in the period whose fate is not known. A guild of
--                       his own (its trader the traders' table names his): those ItemFates leaves unknown, its
--                       sales history not read for their time. Any other guild: every one he did not buy
--         likely, likelyUnits, likelyGold   over `went`, each by the chance the rule gives it of having been a
--                       sale (Figures.Going: nothing at his own guilds' traders, nor for one undercut or put up
--                       again): the sales, units and gold likely among them. Nothing where the guild's sales are
--                       kept (a guild he left, its trader no longer named his): its sales are known, and a gone
--                       listing weighed beside them would count a sale twice
--         removed       a guild of his own: listings gone that its sales history shows unsold (ItemFates.REMOVED)
--         last          the newest time among what is counted: a sale's minute, a sum's day, the hour a listing
--                       was found gone
--         relevant      how many of them are relevant (engine/Relevance, as an item's Sales has them): every sale
--                       and purchase, and each gone listing likely sold (its chance Relevance.LIKELY or more)
--       R.estimate     true where the gone listings are weighed by chance (a trader that is not his own guild's,
--                      of a guild no sale is kept of): the page words the row as an estimate from scans
--       R.trader       the guild's trader; nil where none was ever read (a guild never scanned)
--       R.failed       true where the walk threw (the scheduler logs it once): the reading ends with no row, so
--                      its page says so and is never left waiting
--       R.slotOf[item] the slot of an item's row, nil where it has none: emptied as the caller's next reading
--                      begins, so a taker whose rows are items never reads a slot of another walk. Where spec.again, it
--                      stands instead: an item keeps its slot, whose figures are the walk before's until this one has
--                      made the item again, and one that has nothing left keeps them until the walk ends. So a page
--                      walked again under him shows its rows throughout, out of one holder
--
--   GuildItems.Let(caller) -> true or false
--       as ItemReadings.Let: the walk's rows are wanted no more, and a holder of many is let go
--
-- A listing gone from his own guild's trader that sold is its sale, counted once among `sales` (ItemFates pairs the
-- two, as on an item's Sales); so nothing is counted twice. The chance is Figures', never worked out here.
--
-- Facts that change under the walk: an "item touched" for an item the walk has passed is noted, and the item is
-- made again before the reading ends (a fold moves records between two items and touches both), so the rows are
-- those a walk begun as this one ends would give. After its end a reading follows nothing: the page asks again.
--
-- Cost: one pass of every item's two runs of sales and, where the guild has a trader, its run of goings; Figures.Of
-- only for an item with a listing gone at another's trader in the period. Nothing is made per item once warm: one
-- holder a caller, two scratch holders for the fates' rule. One line as a reading ends (area "reading").
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Work = GM.Work
local Items = GM.Items
local Sales = GM.Sales
local Goings = GM.Goings
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local Figures = GM.Figures
local Rows = GM.Rows
local Readings = GM.Readings
local ItemFates = GM.ItemFates
local Relevance = GM.Relevance

local GuildItems = {}

local BOUGHT = Goings.BOUGHT
local UNKNOWN, REMOVED = ItemFates.UNKNOWN, ItemFates.REMOVED
local COLUMNS = { "item", "kind", "sales", "units", "gold", "went", "likely", "likelyUnits", "likelyGold", "removed", "last",
  "relevant" }

local NONE = {}
local held = {}               -- caller -> its reading
local ids = {}                -- scratch: Sales.Guilds
-- One item's figures as they are added up, written to its row by Put.
local A = { sales = 0, units = 0, gold = 0, went = 0, likely = 0, likelyUnits = 0, likelyGold = 0, removed = 0,
  last = 0, kind = 0, relevant = 0 }
-- The item's sales of the guild and its goings at the trader, as ItemFates.Settle reads them: used again an item.
local SS = { n = 0, order = {}, guild = {}, kind = {}, quantity = {}, total = {}, time = {}, own = {}, summed = {} }
local GG = { n = 0, order = {}, how = {}, trader = {}, kind = {}, stack = {}, total = {}, time = {}, window = {} }
local fates = ItemFates.New()

local function Newest(time, kind)
  if time > A.last then
    A.last, A.kind = time, kind
  end
end

-- The guild's sales of the item: counted in the period, and every one into SS for the fates' rule.
local function AddSales(M, item)
  local guild, since, n = M.guild, M.since, 0
  for i = 1, Sales.Open(item) do
    local kind, guildId, quantity, price, time, own = Sales.Read(i)
    if guildId == guild then
      n = n + 1
      SS.order[n], SS.guild[n], SS.kind[n], SS.quantity[n], SS.total[n], SS.time[n], SS.summed[n] = n, guild, kind,
        quantity, price, time, 0
      SS.own[n] = own and 1 or 0
      if time >= since then
        A.sales, A.units, A.gold = A.sales + 1, A.units + quantity, A.gold + price
        Newest(time, kind)
      end
    end
  end
  for i = 1, Sales.OpenSums(item) do
    local kind, guildId, sales, units, gold, day = Sales.ReadSum(i)
    if guildId == guild then
      n = n + 1
      SS.order[n], SS.guild[n], SS.kind[n], SS.quantity[n], SS.total[n], SS.time[n], SS.summed[n] = n, guild, kind,
        units, gold, day, 1
      SS.own[n] = 0                     -- (a day's sum keeps no seller)
      if day >= since then
        A.sales, A.units, A.gold = A.sales + sales, A.units + units, A.gold + gold
        Newest(day, kind)
      end
    end
  end
  SS.n = n
end

-- The item's goings at the trader into GG, the newest first (ties in the order kept), as an item's Sales has them;
-- one he bought in the period is a sale known. Returns how many others went in the period.
local function AddGoings(M, item)
  local trader, since, n, open = M.trader, M.since, 0, 0
  for i = 1, Goings.Open(item) do
    local kind, at, stack, price, when, how, _, window = Goings.Read(i)
    if at == trader and stack > 0 then
      n = n + 1
      GG.how[n], GG.trader[n], GG.kind[n], GG.stack[n], GG.total[n], GG.time[n], GG.window[n] = how, trader, kind,
        stack, price, when, window * 3600
      local place = n
      while place > 1 and GG.time[GG.order[place - 1]] < when do
        GG.order[place] = GG.order[place - 1]
        place = place - 1
      end
      GG.order[place] = n
      if when >= since then
        if how == BOUGHT then
          A.sales, A.units, A.gold = A.sales + 1, A.units + stack, A.gold + price
          Newest(when, kind)
        else
          open = open + 1
        end
      end
    end
  end
  GG.n = n
  return open
end

-- His own guild's gone listings, told apart by its sales history: one that sold is its sale, counted already.
local function Fated(M)
  ItemFates.Settle(fates, SS, GG, M.covers)
  for slot = 1, GG.n do
    if GG.time[slot] >= M.since then
      local fate = ItemFates.Of(fates, slot)
      if fate == UNKNOWN then
        A.went = A.went + 1
        Newest(GG.time[slot], GG.kind[slot])
      elseif fate == REMOVED then
        A.removed = A.removed + 1
      end
    end
  end
end

-- The gone listings of a guild whose sales are kept and whose trader is not named his: not told apart, so not
-- known, and weighed as no sale beside the sales that are.
local function Unknown(M)
  for slot = 1, GG.n do
    if GG.time[slot] >= M.since and GG.how[slot] ~= BOUGHT then
      A.went = A.went + 1
      Newest(GG.time[slot], GG.kind[slot])
    end
  end
end

-- Another guild's gone listings, each by the chance the rule gives it. False where the deadline came before the item's
-- figures were made.
local function Priced(M, item, deadline)
  local trader, since = M.trader, M.since
  local F = Figures.Of(item, M.now, deadline)
  if not F then
    return false
  end
  M.priced = M.priced + 1
  for i = 1, F.goings do
    local kind, at, stack, total, _, when, how, _, _, chance = Figures.Going(i)
    if at == trader and when >= since and how ~= BOUGHT then
      A.went, A.likely = A.went + 1, A.likely + chance
      A.likelyUnits, A.likelyGold = A.likelyUnits + chance * stack, A.likelyGold + chance * total
      A.relevant = A.relevant + (chance >= Relevance.LIKELY and 1 or 0)
      Newest(when, kind)
    end
  end
  return true
end

-- A slot that is no item's row: one let go by the walk before (End), or a new one.
local function Free(M, R)
  local slot = M.free
  while slot <= R.slots and M.slotOf[R.item[slot]] == slot do
    slot = slot + 1
  end
  M.free = slot + 1
  if slot > R.slots then
    Rows.Slot(R)
  end
  return slot
end

-- Writes the item's figures to its row: a new row where it has something to show, the row it had where it was
-- made before. R.sort[slot]: the walk the row is of (nothing sorts this holder); one of another walk, nothing left of its
-- item, is let go as the walk ends.
local function Put(M, R, item)
  local slot = M.slotOf[item]
  if A.sales + A.went == 0 then
    if slot then
      R.sort[slot] = 0
    end
    return
  end
  slot = slot or Free(M, R)
  M.slotOf[item], R.sort[slot] = slot, M.run
  R.item[slot], R.kind[slot], R.sales[slot], R.units[slot], R.gold[slot] = item, A.kind, A.sales, A.units, A.gold
  R.went[slot], R.likely[slot], R.likelyUnits[slot], R.likelyGold[slot] = A.went, A.likely, A.likelyUnits, A.likelyGold
  R.removed[slot], R.last[slot] = A.removed, A.last
  R.relevant[slot] = A.sales + A.relevant
end

-- Makes one item's row; false where the deadline came before its figures were made, and no row is.
local function Make(M, R, item, deadline)
  A.sales, A.units, A.gold, A.went, A.likely, A.likelyUnits, A.likelyGold = 0, 0, 0, 0, 0, 0, 0
  A.removed, A.last, A.kind, A.relevant = 0, 0, 0, 0
  SS.n = 0
  if M.kept then
    AddSales(M, item)
  end
  if M.trader and AddGoings(M, item) > 0 then
    if M.own then
      Fated(M)
    elseif M.kept then
      Unknown(M)
    elseif not Priced(M, item, deadline) then
      return false
    end
  end
  Put(M, R, item)
  return true
end

-- The reading's end: the rows that hold something, in the order of their items; one line.
local function End(M, R)
  M.on = false
  for slot = 1, R.slots do
    if R.sort[slot] == M.run then
      Rows.Append(R, slot)
    elseif M.slotOf[R.item[slot]] == slot then
      M.slotOf[R.item[slot]] = nil
    end
  end
  Log.Add("reading R01", "a guild's sales: guild %.0f, from %.0f: %.0f row(s) in %.0f ms from the ask (its own %.0f ms in "
    .. "%.0f step(s)); %.0f item(s) walked, %.0f priced, %.0f made again after a change; %s",
    M.guild, M.since, R.n, Clock.Ms() - R.askedMs, M.ownMs, M.steps, M.walked, M.priced, M.again,
    not M.trader and "no trader on record" or M.own and "his own guild's trader"
      or M.kept and "a trader not his, its guild's sales kept" or "another guild's trader")
  Rows.Done(R)
end

local function Step(job, deadline)
  local M = job.reading
  local R = M.R
  local began = Clock.Ms()
  M.steps = M.steps + 1
  while true do
    local item, left = M.left, nil              -- (the item whose figures the step before left half made goes first)
    if item then
      left = not Figures.Of(item, M.now, deadline) and item or nil
    elseif M.at <= Items.Count() then
      item, M.at, M.walked = M.at, M.at + 1, M.walked + 1
    elseif M.lateN > 0 then
      item, M.lateN, M.again = M.late[M.lateN], M.lateN - 1, M.again + 1
      M.mark[item] = nil
    else
      break
    end
    M.left = left or not Make(M, R, item, deadline) and item or nil
    job.midway = M.left ~= nil
    if job.midway or Clock.Ms() >= deadline then
      M.ownMs = M.ownMs + Clock.Ms() - began
      return false
    end
  end
  M.ownMs = M.ownMs + Clock.Ms() - began
  End(M, R)
  return true
end

function GuildItems.Sales(caller, spec, changed)
  local M = held[caller]
  if not M then
    M = { R = Rows.New(COLUMNS), slotOf = {}, late = {}, mark = {}, run = 0, free = 1 }
    M.job = { name = "reading: a guild's sales", label = "Reading", rank = Work.SCREEN, step = Step, reading = M }
    -- However it ends it hears no more of the items; one that threw ends with no row, and its taker is told.
    M.job.done = function(_, reason)
      M.on = false
      if reason == "failed" then
        M.R.n, M.R.failed = 0, true
        Rows.Done(M.R)
      end
    end
    M.R.job = M.job
    held[caller] = M
  end
  local slots = spec.again and M.R.slots or 0
  for item in pairs(spec.again and NONE or M.slotOf) do
    M.slotOf[item] = nil
  end
  for item in pairs(M.mark) do
    M.mark[item] = nil
  end
  local now = Clock.Seconds()
  TraderTable.At(now)
  local trader = Traders.Number(spec.guild)
  M.guild, M.since, M.covers, M.now, M.trader = spec.guild, spec.since or 0, spec.covers, now, trader
  M.own = trader ~= nil and select(6, TraderTable.Arrays())[trader] == 1
  M.kept = false
  for i = 1, Sales.Guilds(ids) do
    M.kept = M.kept or ids[i] == spec.guild
  end
  M.left, M.at, M.lateN, M.walked, M.priced, M.again, M.ownMs, M.steps = nil, 1, 0, 0, 0, 0, 0, 0
  if not (M.kept or trader) then
    M.at = Items.Count() + 1          -- (nothing is kept of the guild: no item is walked)
  end
  M.run, M.free = M.run + 1, 1
  Rows.Clear(M.R, false, changed)
  M.R.slots = slots
  M.R.estimate, M.R.trader, M.R.slotOf, M.R.failed = trader ~= nil and not M.own and not M.kept, trader, M.slotOf, false
  Readings.Begin(caller, M.job)
  M.on = true                         -- (after the beginning, which ends the caller's walk under way: its end is heard first)
  return M.R
end

function GuildItems.Let(caller)
  local M = held[caller]
  Readings.Cancel(caller)
  if not (M and Rows.Heavy(M.R)) then
    return false
  end
  held[caller] = nil
  Readings.Let(caller)
  return true
end

-- An item the walk has passed changed: it is made again before the reading ends.
Signal.On("item touched", function(item)
  for _, M in pairs(held) do
    if M.on and item < M.at and not M.mark[item] then
      M.mark[item], M.lateN = true, M.lateN + 1
      M.late[M.lateN] = item
    end
  end
end)

GM.GuildItems = GuildItems
