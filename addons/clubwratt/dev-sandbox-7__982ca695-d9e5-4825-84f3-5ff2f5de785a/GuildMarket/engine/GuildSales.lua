-- GuildSales: the player's guilds' sales added up by guild over every item kept (Your Guilds, and the Scans' Sold/Day
-- of his own guilds), and with them each guild's real rate: what its own history shows sold a day. The sums are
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
-- The kept sums: one set for the add-on, for each guild by its place: the sales and gold in the days counted from
-- `since` (the clock at their making less the days counted), the sales and gold kept, and the time of its oldest
-- sale. Every reader of a guild's sales reads them here; nothing else walks the items for them. What changes them:
--   a sale added (Sales.ADDED)       added to its guild's sums: kept, and counted where its time is from `since`
--   a sale summed (Sales.SUMMED)     counted by the middle of its day instead of its time; the oldest becomes the
--                                    day's first second where that is earlier
--   records shed by a merge (Sales.Shed: retention past 28 days, a forget of every sale)
--                                    a walk; the kept sums show meanwhile. A walk that met a merge under way is
--                                    made again at the next showing after it, since what a merge sheds goes only
--                                    as it ends
--   the clock                        sales age out of the days counted: once AGE_S has passed since the making, a
--                                    showing has the kept sums at once and a walk begins in the background
--   the setting daysCounted, the facts opened anew    nothing is kept; the next reading waits for a walk
-- A guild's days are worked out at each copy from its oldest sale and the clock, so they follow the clock exactly.
-- The moves of an item's fold change no guild's sales; a fold's moves made between two items' turns in a walk can
-- count their sales twice or not at all until the next walk.
--
-- A walk reads every item's sales once, CHUNK items between two looks at the clock, into sums of its own beside
-- the kept ones (shown meanwhile); a sale added or summed meanwhile goes into the walk's sums too where its item was
-- walked already. Its steps are the background job's, or those of a reading that waits for it. One log line as a
-- walk ends, where it walked any item (with no guild kept, none is walked): how long, how many items, why. Held: a few arrays of numbers by guild (44 at the most), nothing made
-- per item or per showing once warm.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Work = GM.Work
local Settings = GM.Settings
local Items = GM.Items
local Sales = GM.Sales
local Rows = GM.Rows
local Readings = GM.Readings

local ceil = math.ceil

local GuildSales = {}

GuildSales.MADE = "guild sales made"
Signal.Declare(GuildSales.MADE)

local DAY = 86400
local CHUNK = 64
-- How long the window's start may lag the clock before a showing begins a walk: sales of the hour past the days
-- counted stay counted until then, 1/168 of a week's sales. A walk costs about 1.15 s of the console's time for
-- 22,000 items (export 108), so one an hour at the most is under 0.05% of it.
local AGE_S = 3600
local NONE = math.huge     -- the oldest sale of a guild with none
local COLUMNS = { "guild", "sales", "gold", "days", "salesDay", "goldDay", "salesKept", "goldKept" }

local function Sums()
  return { sales = {}, gold = {}, salesKept = {}, goldKept = {}, oldest = {}, since = 0 }
end

local K, W = Sums(), Sums()            -- the kept sums; the walk's
local placeOf, guilds = {}, 0          -- guild id -> its place in the sums; how many places
local kept = { whole = false, at = 0, days = 0, shed = 0, store = nil, lost = nil }
local walk = { on = false, at = 1, now = 0, days = 0, shed = 0, merging = false, store = nil, why = nil, items = 0,
  askedMs = 0, ownMs = 0, steps = 0 }
local held = {}                        -- caller -> its reading's holder and job
local ids = {}                         -- scratch: Sales.Guilds

local function Clear(S, p)
  S.sales[p], S.gold[p], S.salesKept[p], S.goldKept[p], S.oldest[p] = 0, 0, 0, 0, NONE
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
end

-- A single sale taken into its day's sum: counted by the middle of the day instead of its time.
local function Summed(S, p, price, time, day)
  if time >= S.since then
    S.sales[p], S.gold[p] = S.sales[p] - 1, S.gold[p] - price
  end
  if day + DAY / 2 >= S.since then
    S.sales[p], S.gold[p] = S.sales[p] + 1, S.gold[p] + price
  end
  if day < S.oldest[p] then
    S.oldest[p] = day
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

local function Item(item)
  local since = W.since
  for i = 1, Sales.Open(item) do
    local _, guildId, quantity, price, time = Sales.Read(i)
    if quantity > 0 then
      Add(W, Place(guildId), 1, price, time >= since, time)
    end
  end
  for i = 1, Sales.OpenSums(item) do
    local _, guildId, sales, units, gold, day = Sales.ReadSum(i)
    if units > 0 then
      Add(W, Place(guildId), sales, gold, day + DAY / 2 >= since, day)
    end
  end
end

-- The walk's sums become the kept ones; one line says so; `tell` emits MADE (a walk a reading waited for is shown
-- by that reading).
local function End(tell)
  walk.on = false
  for p = 1, guilds do
    K.sales[p], K.gold[p], K.salesKept[p], K.goldKept[p] = W.sales[p], W.gold[p], W.salesKept[p], W.goldKept[p]
    K.oldest[p] = W.oldest[p]
  end
  K.since = W.since
  local _, merging = Sales.Shed()
  kept.whole, kept.at, kept.days, kept.lost = true, walk.now, walk.days, nil
  kept.shed = (walk.merging or merging) and -1 or walk.shed
  if walk.items > 0 then
    Log.Add("engine", "guild sales: made whole in %.0f ms (its own %.0f ms in %.0f step(s)), %.0f items walked, "
      .. "%.0f guild(s); why: %s", Clock.Ms() - walk.askedMs, walk.ownMs, walk.steps, walk.items, guilds, walk.why)
  end
  if tell then
    Signal.Emit(GuildSales.MADE)
  end
end

-- Steps the walk until the deadline; true once it has ended (where none goes on, at once).
local function Walk(deadline, tell)
  if not walk.on then
    return true
  end
  local began, last = Clock.Ms(), Items.Count()
  while walk.at <= last do
    local to = walk.at + CHUNK - 1 < last and walk.at + CHUNK - 1 or last
    for item = walk.at, to do
      Item(item)
    end
    walk.items = walk.items + to - walk.at + 1
    walk.at = to + 1
    if Clock.Ms() >= deadline and walk.at <= last then
      break
    end
  end
  walk.ownMs, walk.steps = walk.ownMs + Clock.Ms() - began, walk.steps + 1
  if walk.at <= last then
    return false
  end
  End(tell)
  return true
end

local making = { name = "making: the guilds' sales", rank = Work.BACKGROUND,
  step = function(_, deadline) return Walk(deadline, true) end }

-- Begins a walk from the first item, over the days counted now; a guild with no sale kept has its place.
local function Begin(why)
  local now = Clock.Seconds()
  walk.on, walk.at, walk.now, walk.why, walk.items = true, 1, now, why, 0
  walk.shed, walk.merging = Sales.Shed()
  walk.days, walk.store = Settings.Get("daysCounted"), Sales.Store()
  walk.askedMs, walk.ownMs, walk.steps = Clock.Ms(), 0, 0
  W.since = now - walk.days * DAY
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

local function Shown()
  return kept.whole and kept.days == Settings.Get("daysCounted")
end

-- Why the kept sums want a walk at `now`; nothing where they are whole.
local function Why(now)
  if not kept.whole then
    return kept.lost or "first need"
  elseif kept.days ~= Settings.Get("daysCounted") then
    return "the days counted changed"
  elseif (Sales.Shed()) ~= kept.shed then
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

Signal.On(Sales.ADDED, function(item, guildId, price, time)
  if kept.store ~= Sales.Store() then
    return
  end
  local p = Place(guildId)
  if kept.whole then
    Add(K, p, 1, price, time >= K.since, time)
  end
  if walk.on and item < walk.at then
    Add(W, p, 1, price, time >= W.since, time)
  end
end)

Signal.On(Sales.SUMMED, function(item, guildId, price, time, day)
  if kept.store ~= Sales.Store() then
    return
  end
  local p = Place(guildId)
  if kept.whole then
    Summed(K, p, price, time, day)
  end
  if walk.on and item < walk.at then
    Summed(W, p, price, time, day)
  end
end)

GM.GuildSales = GuildSales
