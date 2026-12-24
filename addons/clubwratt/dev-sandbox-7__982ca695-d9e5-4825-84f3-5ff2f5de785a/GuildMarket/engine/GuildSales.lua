-- GuildSales: the player's guilds' sales added up by guild over every item kept (the words of his guilds' sales
-- beside their rows, features/scans/Guilds.lua, and the Scans' Sold/Day of his own guilds), and with them each guild's real rate: what its own history shows sold a day. The sums are
-- kept between showings and changed by what changes them, so a showing copies a few numbers and walks no item.
--
--   GuildSales.Reading(caller, changed) -> R
--       a job of rank SCREEN, cancelled by the caller's next reading (Readings.Begin), that fills one `Rows`
--       holder kept for the caller (engine/Rows.lua states the holder and the taker). A row a guild whose sales
--       are kept (Sales.Guilds, in that order), then one row for all of them together (guild 0), the last.
--       No guild kept, no row. Its first step, the frame after the ask, copies the kept sums into the rows; it
--       waits only where none are kept for the days counted now (the first need of a UI load, a change of the
--       setting daysCounted, the facts opened anew), and then makes them in its own steps. Columns, by slot:
--         guild                 the guild's id (0: all of them)
--         sales, gold           the sales (records, whatever their quantities: a day's sum counts its sales) and
--                               their gold, in the days counted (the setting daysCounted, as Figures counts an
--                               item's `sales`: a day's sum by the middle of its day)
--         days                  the days those are over: the days counted, or fewer where the guild's history
--                               kept reaches back less far: the whole days back to its oldest sale kept (a
--                               day's sum from its first second), the day it falls in counted, 1 at the least.
--                               For all of them: the most days of any guild
--         salesDay, goldDay     those a day: sales / days, gold / days. For all of them: the guilds' own added up
--         salesKept, goldKept   every sale kept of the guild (28 days at the most) and their gold
--   GuildSales.Slot(R, guildId) -> slot or nothing    the guild's row in the holder (0: the row for all)
--   GuildSales.Prepare()        makes the sums in the background where none are kept or they are due (below):
--                               what a feature calls ahead of its first showing
--   GuildSales.MADE             "guild sales made": the sums were made whole by a walk in the background; a
--                               page that shows them asks again
--
-- The guild's real rate a day, the Scans' Sold/Day of his own guild's trader, is `salesDay`. It is the guild's,
-- across the weekly change of traders (James: "for new users, it would be useful to still have that 7 days of
-- history"): a figure of the guild, not of the stall it stands at.
--
-- The figure of the stall is its sales in given hours: beside the sums each guild's sales are kept by the hour, his
-- own left out, over the last HOURS hours before a making and those since, made and changed as the sums are. They
-- are handed to the traders' table as its Known (TraderTable.Known: a guild's sales from one time to another, an
-- hour cut counting its share, and whether the sums are whole), where a district's estimates are read against
-- them; a making ends by telling it (TraderTable.Rescale), before MADE. Beside them each guild's newest sale kept is
-- handed to the table as its Newest:
-- for a guild he has left, the cut after which its trader is another's (TraderTable.Cut). Known answers only for
-- hours its history holds whole:
--   GuildSales.Covers(fn)       hands in fn(guildId, from, to) -> true where the days read hold every sale of the
--                               guild in those seconds (capture's HistoryHeld.Covers, handed in by the wiring: the
--                               engine uses nothing of capture). With none handed in, Known knows no hours
--
-- The kept sums: one set for the add-on, for each guild by its place: the sales and gold in the days counted from
-- `since` (the clock at their making less the days counted), the sales and gold kept, and the time of its oldest
-- sale. Every reader of a guild's sales reads them here; nothing else walks the items for them. What changes them:
--   a sale added (Sales.ADDED)       added to its guild's sums: kept, and counted where its time is from `since`
--   records shed by a merge (Sales.Shed: retention past 28 days, a forget of every sale)
--                                    a walk; the kept sums show meanwhile. A merge sheds a stretch at a time over
--                                    half a minute and more, so no walk is begun for that while one runs: the sums
--                                    are made again at the next showing after it, once (Sales.MERGED: a page that
--                                    shows them asks again)
--   the clock                        sales age out of the days counted: once AGE_S has passed since the making, a
--                                    showing has the kept sums at once and a walk begins in the background
--   the setting daysCounted, the facts opened anew    nothing is kept; the next reading waits for a walk
-- A guild's days are worked out at each copy from its oldest sale and the clock, so they follow the clock exactly.
-- The moves of an item's fold change no guild's sales; a fold's moves made between two items' turns in a walk can
-- count their sales twice or not at all until the next walk.
--
-- A walk reads every item's sales once, looking at the clock after each item and each SALES sales of one, into sums of its
-- own beside the kept ones (shown meanwhile); a sale added meanwhile goes into the walk's sums too where its item was
-- walked already (one of the item left half way is met at its end). Where that item's sales are shed or moved by a fold
-- meanwhile, the walk begins again. Its steps are the background job's, or those of a reading that waits for it. One log line as a
-- walk ends, where it walked any item (with no guild kept, none is walked): how long, how many items, why. Held: a few arrays of numbers by guild (44 at the most), and two arrays of
-- HOURS numbers a guild and more, the kept hours (those since the making added) and the walk's; nothing made per
-- item or per showing once warm.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Runs = GM.Runs
local Signal = GM.Signal
local Work = GM.Work
local Settings = GM.Settings
local Items = GM.Items
local Sales = GM.Sales
local Rows = GM.Rows
local Readings = GM.Readings

local ceil, floor = math.ceil, math.floor

local TraderTable = GM.TraderTable

local GuildSales = {}

GuildSales.MADE = "guild sales made"
Signal.Declare(GuildSales.MADE)

local DAY = 86400
-- How long the window's start may lag the clock before a showing begins a walk: sales of the hour past the days
-- counted stay counted until then, 1/168 of a week's sales. A walk costs about 1.15 s of the console's time for
-- 22,000 items (export 108), so one an hour at the most is under 0.05% of it.
local AGE_S = 3600
local NONE = math.huge     -- the oldest sale of a guild with none
local COLUMNS = { "guild", "sales", "gold", "days", "salesDay", "goldDay", "salesKept", "goldKept" }
-- The hours a guild's sales are kept by the hour: the 28 days the store keeps sales (Sales.Retain) and their first
-- hour. The traders' table takes a trader's lines as far back as its guild has stood where it stands, which can be
-- weeks; no hour older than the sales kept can be known whole. Two arrays a guild of these: about 11 KB each.
local HOURS = 28 * 24 + 1

local function Sums()
  return { sales = {}, gold = {}, salesKept = {}, goldKept = {}, oldest = {}, newest = {}, since = 0, hours = {},
    base = 0 }
end

local K, W = Sums(), Sums()            -- the kept sums; the walk's
local placeOf, guilds = {}, 0          -- guild id -> its place in the sums; how many places
local kept = { whole = false, at = 0, days = 0, shed = 0, store = nil, lost = nil }
local SALES = 64           -- an item's sales walked between two looks at the clock: his busiest has thousands
-- `sale`: the next sale of the item under way, and that item's version (Sales' run of it) as it was left.
local walk = { on = false, at = 1, sale = 1, version = 0, now = 0, days = 0, shed = 0, store = nil, why = nil, items = 0,
  askedMs = 0, ownMs = 0, steps = 0 }
local held = {}                        -- caller -> its reading's holder and job
local covers = nil                     -- GuildSales.Covers's function
local ids = {}                         -- scratch: Sales.Guilds

local function Clear(S, p)
  S.sales[p], S.gold[p], S.salesKept[p], S.goldKept[p], S.oldest[p], S.newest[p] = 0, 0, 0, 0, NONE, 0
  local a = S.hours[p] or {}
  for h in pairs(a) do
    a[h] = nil
  end
  for h = 1, HOURS do
    a[h] = 0
  end
  S.hours[p] = a
end

local function Place(guildId)
  local p = placeOf[guildId]
  if not p then
    guilds = guilds + 1
    p = guilds
    placeOf[guildId] = p
    Clear(K, p)
    Clear(W, p)
  end
  return p
end

local function Add(S, p, sales, gold, counted, time)
  S.salesKept[p], S.goldKept[p] = S.salesKept[p] + sales, S.goldKept[p] + gold
  if counted then
    S.sales[p], S.gold[p] = S.sales[p] + sales, S.gold[p] + gold
  end
  if time < S.oldest[p] then
    S.oldest[p] = time
  end
  if time > S.newest[p] then
    S.newest[p] = time
  end
end

-- A single sale not his into its hour, where the hour is kept.
local function Hour(S, p, time)
  local h = floor(time / 3600) - S.base + 1
  if h >= 1 then
    local a = S.hours[p]
    a[h] = (a[h] or 0) + 1
  end
end

-- The facts open now are not those the sums were made from: nothing is kept, no walk goes on.
local function Reset(why)
  for guildId in pairs(placeOf) do
    placeOf[guildId] = nil
  end
  guilds = 0
  kept.whole, kept.store, kept.lost = false, Sales.Store(), why
  walk.on = false
end

-- On with the sales of the item under way until the deadline; its run is opened once a step. Returns whether all of them are
-- walked. The day sums of an earlier build, a few at the most, go in one piece.
local function Item(item, deadline)
  local since, last = W.since, Sales.Open(item)
  while walk.sale <= last do
    for i = walk.sale, math.min(last, walk.sale + SALES - 1) do
      local _, guildId, quantity, price, time, own = Sales.Read(i)
      if quantity > 0 then
        local p = Place(guildId)
        Add(W, p, 1, price, time >= since, time)
        if not own then
          Hour(W, p, time)
        end
      end
    end
    walk.sale = walk.sale + SALES
    if walk.sale <= last and Clock.Ms() >= deadline then
      walk.version = Runs.Version(Sales.Store(), item)
      return false
    end
  end
  for i = 1, Sales.OpenSums(item) do
    local _, guildId, sales, units, gold, day = Sales.ReadSum(i)
    if units > 0 then
      Add(W, Place(guildId), sales, gold, day + DAY / 2 >= since, day)
    end
  end
  walk.sale = 1
  return true
end

-- The walk's sums become the kept ones; one line says so; `tell` emits MADE (a walk a reading waited for is shown
-- by that reading).
local function End(tell)
  walk.on = false
  for p = 1, guilds do
    K.sales[p], K.gold[p], K.salesKept[p], K.goldKept[p] = W.sales[p], W.gold[p], W.salesKept[p], W.goldKept[p]
    K.oldest[p], K.newest[p] = W.oldest[p], W.newest[p]
  end
  K.since = W.since
  K.hours, W.hours, K.base = W.hours, K.hours, W.base
  kept.whole, kept.at, kept.days, kept.lost, kept.shed = true, walk.now, walk.days, nil, walk.shed
  TraderTable.Rescale()
  if walk.items > 0 then
    Log.Add("engine N03", "guild sales: made whole in %.0f ms (its own %.0f ms in %.0f step(s)), %.0f items walked, "
      .. "%.0f guild(s); why: %s", Clock.Ms() - walk.askedMs, walk.ownMs, walk.steps, walk.items, guilds, walk.why)
  end
  if tell then
    Signal.Emit(GuildSales.MADE)
  end
end

local making                           -- the background job that steps a walk

-- Begins a walk from the first item, over the days counted now; a guild with no sale kept has its place.
local function Begin(why)
  local now = Clock.Seconds()
  walk.on, walk.at, walk.sale, walk.now, walk.why, walk.items = true, 1, 1, now, why, 0
  walk.shed, walk.days, walk.store = (Sales.Shed()), Settings.Get("daysCounted"), Sales.Store()
  walk.askedMs, walk.ownMs, walk.steps, walk.moves = Clock.Ms(), 0, 0, Sales.Moves()
  W.since, W.base = now - walk.days * DAY, floor(now / 3600) - HOURS + 1
  for p = 1, guilds do
    Clear(W, p)
  end
  local n = Sales.Guilds(ids)
  for g = 1, n do
    Place(ids[g])
  end
  if n == 0 then
    walk.at = Items.Count() + 1     -- (no guild: no sale to find; one added meanwhile is kept as it comes)
  end
  if not (making.life and not making.life.ended) then
    Work.Add(making)
  end
end

-- Steps the walk until the deadline; true once it has ended (where none goes on, at once).
local function Walk(deadline, tell)
  if not walk.on then
    return true
  end
  local began, last = Clock.Ms(), Items.Count()
  if walk.sale > 1 and walk.version ~= Runs.Version(Sales.Store(), walk.at) then
    Begin(walk.why)                   -- (the item left half way is not as it was: what was added of it cannot be told)
  end
  while walk.at <= last do
    if not Item(walk.at, deadline) then
      break
    end
    walk.items, walk.at = walk.items + 1, walk.at + 1
    if Clock.Ms() >= deadline then
      break
    end
  end
  walk.ownMs, walk.steps = walk.ownMs + Clock.Ms() - began, walk.steps + 1
  if walk.at <= last then
    return false
  elseif walk.moves ~= Sales.Moves() then
    Begin(walk.why)                   -- (sales moved between an item walked and one not: counted twice, or not at all)
    return false
  end
  End(tell)
  return true
end

-- (A page told of the sums asks for them in that very step, and may find them due again: the job then goes on.)
making = { name = "making: the guilds' sales", rank = Work.BACKGROUND,
  step = function(_, deadline) return Walk(deadline, true) and not walk.on end,
  done = function(_, reason)
    if reason == "failed" then
      walk.on = false                 -- (it threw: the next need begins it anew, where one left on would hold every other off)
    end
  end }

local function Shown()
  return kept.whole and kept.days == Settings.Get("daysCounted")
end

-- Why the kept sums want a walk at `now`; nothing where they are whole.
local function Why(now)
  local shed, merging = Sales.Shed()
  if not kept.whole then
    return kept.lost or "first need"
  elseif kept.days ~= Settings.Get("daysCounted") then
    return "the days counted changed"
  elseif shed ~= kept.shed and not merging then
    return "sales shed from the store"
  elseif now - kept.at >= AGE_S then
    return "an hour or more since the last making"
  end
  return nil
end

-- Begins a walk where one is due and none goes on over the days counted now.
local function Due(now)
  if kept.store ~= Sales.Store() then
    Reset(kept.store and "the facts opened anew" or nil)
  end
  local why = Why(now)
  if why and not (walk.on and walk.days == Settings.Get("daysCounted")) then
    Begin(why)
  end
end

-- Copies the kept sums into a holder's rows, each guild's days by the clock.
local function Copy(R, now)
  local days, all = kept.days, nil
  local n = Sales.Guilds(ids)
  for g = 1, n + (n > 0 and 1 or 0) do
    local slot = Rows.Slot(R)
    R.sort[slot], R.tie[slot] = slot, slot
    if g <= n then
      local p = Place(ids[g])
      local d = ceil((now - K.oldest[p]) / DAY)
      d = d < 1 and 1 or d < days and d or days
      R.guild[slot], R.sales[slot], R.gold[slot], R.days[slot] = ids[g], K.sales[p], K.gold[p], d
      R.salesKept[slot], R.goldKept[slot], R.salesDay[slot], R.goldDay[slot] = K.salesKept[p], K.goldKept[p],
        K.sales[p] / d, K.gold[p] / d
    else
      all = slot
      R.guild[all], R.days[all] = 0, 1
      R.sales[all], R.gold[all], R.salesKept[all], R.goldKept[all], R.salesDay[all], R.goldDay[all] = 0, 0, 0, 0, 0, 0
      for position = 1, R.n do
        local s = R.order[position]
        R.sales[all], R.gold[all] = R.sales[all] + R.sales[s], R.gold[all] + R.gold[s]
        R.salesKept[all], R.goldKept[all] = R.salesKept[all] + R.salesKept[s], R.goldKept[all] + R.goldKept[s]
        R.salesDay[all], R.goldDay[all] = R.salesDay[all] + R.salesDay[s], R.goldDay[all] + R.goldDay[s]
        R.days[all] = R.days[s] > R.days[all] and R.days[s] or R.days[all]
      end
    end
    Rows.Append(R, slot)
  end
end

local function ReadStep(job, deadline)
  local R = job.reading.R
  if not Shown() then
    if not walk.on then
      Due(Clock.Seconds())
    end
    if not Walk(deadline, false) or not Shown() then
      return false
    end
  end
  Copy(R, Clock.Seconds())
  Rows.Done(R)
  return true
end

function GuildSales.Reading(caller, changed)
  local M = held[caller]
  if not M then
    M = { R = Rows.New(COLUMNS) }
    M.job = { name = "reading: the guilds' sales", rank = Work.SCREEN, step = ReadStep, reading = M }
    M.R.job = M.job
    held[caller] = M
  end
  Rows.Clear(M.R, false, changed)
  Due(Clock.Seconds())
  Readings.Begin(caller, M.job)
  return M.R
end

function GuildSales.Prepare()
  Due(Clock.Seconds())
end

function GuildSales.Slot(R, guildId)
  for position = 1, R.n do
    local slot = R.order[position]
    if R.guild[slot] == guildId then
      return slot
    end
  end
  return nil
end

Signal.On(Sales.ADDED, function(item, guildId, price, time, own)
  if kept.store ~= Sales.Store() then
    return
  end
  local p = Place(guildId)
  if kept.whole then
    Add(K, p, 1, price, time >= K.since, time)
    if not own then
      Hour(K, p, time)
    end
  end
  if walk.on and item == walk.at and walk.sale > 1 then
    walk.version = walk.version + 1   -- (the item left half way: the walk meets this one at its end)
  elseif walk.on and item < walk.at then
    Add(W, p, 1, price, time >= W.since, time)
    if not own then
      Hour(W, p, time)
    end
  end
end)

function GuildSales.Covers(fn)
  covers = fn
end

-- The guild's sales from `from` to `to` (seconds), his own left out, from the kept hours: an hour the span cuts
-- counts its share, its sales taken as spread evenly over it. Nothing where the sums kept are not whole or of
-- other facts, where `from` is older than the hours kept, or where its history read does not hold every sale of
-- those seconds (covers): a gap would read as hours that sold nothing.
local function Between(guildId, from, to)
  local p = placeOf[guildId]
  if not (kept.whole and kept.store == Sales.Store() and p and from >= K.base * 3600 and covers
      and covers(guildId, from, to)) then
    return nil
  end
  local a, base, sales = K.hours[p], K.base, 0
  for h = floor(from / 3600), floor((to - 1) / 3600) do
    local start = h * 3600
    local cut = ((start + 3600 < to and start + 3600 or to) - (start > from and start or from)) / 3600
    sales = sales + (a[h - base + 1] or 0) * cut
  end
  return sales
end

-- The time of the guild's newest sale kept (0: none), from the kept sums; nothing where they are not whole or are
-- of other facts.
local function Newest(guildId)
  if not (kept.whole and kept.store == Sales.Store()) then
    return nil
  end
  local p = placeOf[guildId]
  return p and K.newest[p] or 0
end

-- Whether the sums Between reads are made whole, of the facts open: until then the traders' table's figures are
-- about to be scaled anew, so no busy line is made of them.
local function Whole()
  return kept.whole and kept.store == Sales.Store()
end

TraderTable.Known(Between, Whole)
TraderTable.Newest(Newest)

GM.GuildSales = GuildSales
