-- Index: the only data derived for every item: three numbers an item, packed from small codes, that let a
-- Market reading find its candidates in one pass of numbers. The codes are hints for ordering and are never
-- shown: every figure a row shows is made by Figures.Of in the reading that hands the row over.
--
-- The three numbers of an item, each a whole number under 2^53 (the fields from the lowest up, with their sizes):
--   n1   flags 256 (Index.MADE, STALE, FRESH, BACK, DEAL, FAST, SCALP, HAS) . category 16 . the hour it was made
--        1,024 (hours since 2026, modulo) . the count of listings 4,096 . the Sells sort 8,192 (tier x 1,024 + a
--        deal's return) . 1 where it has a going at a trader it has no standing listing at . 1 where the game
--        was never asked its category (Index.BARE_AT, the highest field: n1 >= Index.BARE_AT says so)
--   n2   when the representative was put up 2^17 (hours since 2026) . the soonest end 2^17 (hours) . its price for
--        one 4,096 (a log scale of 0.7% a step) . the versions it was made under 128
--   n3   when it was last seen 2^22 (minutes since 2026) . its margin 8,192 . its return 2,048 . the confidence 128
-- Times are kept, never ages, so a code does not move with the clock. A code never orders two items against their
-- true figures: equal figures have equal codes, and a greater figure no lesser code. Never made is 0, 0, 0.
--
--   Index.Write(item, F)         sets the item's codes from the record Figures.Of made (Figures calls it after
--                                every making, so codes are as young as the last ask of the item)
--   Index.Codes(F) -> n1, n2, n3 the numbers a record gives at the versions standing, with no queue flag
--   Index.Get(item) -> n1, n2, n3
--   Index.Code(sort, n1, n2, n3) the code of one of the eight sorts: conf, count, age, lo, margin, return, sales,
--                                seen. Index.SORTS[sort] = { page, div, mod, flip, ... } says where it lies
--                                (floor(n<page> / div) % mod) and whether a greater code is a lesser figure (age:
--                                the code is when it was put up)
--   Index.Exact(spec, code)      true where items of that code have one figure: a count under 4,095, a margin
--                                under 1,024 gold, a return under 512 percent, any confidence or time; never a
--                                price for one, which is on a scale of steps
--   Index.Bit(n1, flag)          true where the flag is set;  Index.Category(n1)
--   Index.Pages() -> P1, P2, P3  the three `Pages` arrays by item number, for a reading's pass
--   Index.Epoch()                the number the versions standing have in n2
--   Index.Stale(item)            true where the item was never made, an event marked it, or its codes were made
--                                under settings or an outside table that moved
--   Index.Touch(item)            marks the item stale and queues it for the next frames (rank FRESH)
--   Index.Check()                notices a moved version: the settings' or the outside table's makes every item
--                                stale (a new epoch) and asks for the sweep at once; a trader whose own figures
--                                moved (its rank by a twentieth, its turnover, its place) makes stale the items
--                                it lists and those with a going at it (queued, rank BACKGROUND). A figure of the
--                                traders' table that every item shares (the median turnover, the counts of
--                                traders watched, the player's guilds) makes nothing stale when it moves: a row
--                                shown is always made fresh, so only the order's hints age, and the sweep, which
--                                makes anew every item made SWEEP_H hours ago or more, carries the move within
--                                a day
--   Index.Sweep()                starts the slow sweep where it is not under way: one look at every item's
--                                numbers, making anew those never made, marked, made under other versions, made
--                                over SWEEP_H hours ago, or whose soonest end has passed. It is the one piece of
--                                work that follows the size of the store, and runs at rank BACKGROUND
--   Index.Derived()              how many times codes were written since the add-on loaded
--   Index.Pack() -> texts, items every item's numbers as texts under 1,800 bytes (64 items, 27 bytes each, a
--                                text), then the items with a going at a trader they are not listed at, each
--                                with that trader (5 bytes a pair, 350 a text)
--   Index.Unpack(texts, items, now)
--                                takes what Pack made, as made under the versions standing at `now`
--
-- What starts the work: "item touched" and "item folded" queue their items and add the FRESH job; "read ended"
-- runs Check and adds the BACKGROUND job where anything waits; the first event of a clock hour also asks for a
-- sweep, and so does a Market reading that met items never made or stale. A job ends when its queue is empty: none waits. "index settled" is emitted as a sweep ends.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Digits = GM.Digits
local Pages = GM.Pages
local Work = GM.Work
local Saved = GM.Saved
local Settings = GM.Settings
local Outside = GM.Outside
local Items = GM.Items
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local Evidence = GM.Evidence
local Figures = GM.Figures

local Index = {}

Index.MADE, Index.STALE, Index.FRESH, Index.BACK = 1, 2, 4, 8
Index.DEAL, Index.FAST, Index.SCALP, Index.HAS = 16, 32, 64, 128
Index.BARE_AT = 2 ^ 48

local MADE, STALE, FRESH, BACK = 1, 2, 4, 8
local CATEGORY_AT, MADE_AT, COUNT_AT, SALES_AT, GONE_AT, BARE_AT = 2 ^ 8, 2 ^ 12, 2 ^ 22, 2 ^ 34, 2 ^ 47, 2 ^ 48
local SOONEST_AT, LO_AT, EPOCH_AT = 2 ^ 17, 2 ^ 34, 2 ^ 46
local MARGIN_AT, RETURN_AT, CONF_AT = 2 ^ 22, 2 ^ 35, 2 ^ 46
local HOURS, MINUTES, MADE_HOURS, EPOCHS = 2 ^ 17, 2 ^ 22, 1024, 128
local SWEEP_H = 24            -- the sweep makes anew what was made this many hours ago or more
local LOOKS = 64              -- the sweep looks at this many items between two looks at the clock
local SAY_FROM = 100          -- the BACKGROUND job writes its line where it made this many items anew
local PACKED, A_TEXT = 27, 64 -- bytes an item packed; items a text
local PAIR, PAIRS = 5, 350    -- bytes of an item with a trader it went from; such pairs a text
local LOW5 = 90 ^ 5

-- Beside where a code lies: `unit` is the size of the part that is a scale (the whole code, or a deal's return
-- under the Sells tier), `center` where a signed scale has its zero, `exactTo` how far from it the scale is the
-- figure itself.
Index.SORTS = {
  conf = { page = 3, div = CONF_AT, mod = 128, flip = false, unit = 128, center = 0, exactTo = 128 },
  count = { page = 1, div = COUNT_AT, mod = 4096, flip = false, unit = 4096, center = 0, exactTo = 4095 },
  age = { page = 2, div = 1, mod = HOURS, flip = true, unit = HOURS, center = 0, exactTo = HOURS },
  lo = { page = 2, div = LO_AT, mod = 4096, flip = false, unit = 4096, center = 0, exactTo = 0 },
  margin = { page = 3, div = MARGIN_AT, mod = 8192, flip = false, unit = 8192, center = 4096, exactTo = 1024 },
  ["return"] = { page = 3, div = RETURN_AT, mod = 2048, flip = false, unit = 2048, center = 1024, exactTo = 512 },
  sales = { page = 1, div = SALES_AT, mod = 8192, flip = false, unit = 1024, center = 0, exactTo = 512 },
  seen = { page = 3, div = 1, mod = MINUTES, flip = false, unit = MINUTES, center = 0, exactTo = MINUTES },
}

local floor, log = math.floor, math.log
local EPOCH = Saved.EPOCH
local In = Evidence.In

Signal.Declare("index settled")

local P1, P2, P3 = Pages.New(), Pages.New(), Pages.New()
local epoch = 0
local seenSettings, seenOutside, seenTable = -1, -1, 0
local derived = 0
-- The two queues: items in the order they were marked, read from `head`.
local fresh, freshHead, freshTail = {}, 1, 0
local back, backHead, backTail = {}, 1, 0
-- The sweep: the next item to look at, how many are left of the round, whether a round is asked for.
local sweepAt, sweepLeft, sweepAsked, sweepHour = 1, 0, false, -1
-- By trader: the items with a going at it and no standing listing there, in rising order.
local goneAt = {}
local listedRun, run = {}, 0
local scratch, buf = {}, {}
local freshJob, backJob
local backMade = 0

function Index.Pages()
  return P1, P2, P3
end

function Index.Epoch()
  return epoch
end

function Index.Derived()
  return derived
end

function Index.Get(item)
  return Pages.Get(P1, item) or 0, Pages.Get(P2, item) or 0, Pages.Get(P3, item) or 0
end

function Index.Bit(n1, flag)
  return n1 % (flag * 2) >= flag
end

function Index.Category(n1)
  return floor(n1 / CATEGORY_AT) % 16
end

function Index.Code(sort, n1, n2, n3)
  local spec = Index.SORTS[sort]
  local n = spec.page == 1 and n1 or spec.page == 2 and n2 or n3
  return floor(n / spec.div) % spec.mod
end

function Index.Exact(spec, code)
  local part = code % spec.unit
  if spec.center > 0 then
    part = part >= spec.center and part - spec.center or spec.center - 1 - part
  end
  return part < spec.exactTo
end

-- A whole number from 0 to `most` that rises with x: x itself under `exact`, then steps of a log scale.
local function Scale(x, exact, steps, most)
  if x < exact then
    return x > 0 and floor(x) or 0
  end
  local code = exact + floor(log(x / exact) * steps)
  return code < most and code or most
end

local function Signed(x, exact, steps, half)
  if x >= 0 then
    return half + Scale(x, exact, steps, half - 1)
  end
  return half - 1 - Scale(-x, exact, steps, half - 1)
end

local function Clamp(x, most)
  x = floor(x)
  return x < 0 and 0 or x > most and most or x
end

-- 1 where the item last made has a going at a trader it has no standing listing at.
local function GoneElsewhere()
  if In.goings == 0 then
    return 0
  end
  run = run + 1
  for i = 1, In.listings do
    listedRun[In.listingTrader[i]] = run
  end
  for i = 1, In.goings do
    if listedRun[In.goingTrader[i]] ~= run then
      return 1
    end
  end
  return 0
end

function Index.Codes(F)
  local has = F.has == 1
  local flags = MADE + F.deal * Index.DEAL + F.fast * Index.FAST + F.scalp * Index.SCALP + (has and Index.HAS or 0)
  local percent = (F.deal == 1 and F.percent > 0) and F.percent or 0
  local n1 = flags + F.category * CATEGORY_AT + floor((F.now - EPOCH) / 3600) % MADE_HOURS * MADE_AT
    + Clamp(F.count, 4095) * COUNT_AT + (F.tier * 1024 + Scale(percent, 512, 64, 1023)) * SALES_AT
    + (F.goings > 0 and GoneElsewhere() or 0) * GONE_AT + (F.bare == 1 and BARE_AT or 0)
  if not has then
    return n1, epoch * EPOCH_AT, Clamp(F.conf, 127) * CONF_AT + Signed(0, 1024, 190, 4096) * MARGIN_AT
      + Signed(0, 512, 64, 1024) * RETURN_AT
  end
  local n2 = Clamp((F.put - EPOCH) / 3600, HOURS - 1) + Clamp((F.soonest - EPOCH) / 3600, HOURS - 1) * SOONEST_AT
    + Clamp(log(1 + F.repEach * 100) * 150, 4095) * LO_AT + epoch * EPOCH_AT
  local n3 = Clamp((F.seenAt - EPOCH) / 60, MINUTES - 1) + Signed(F.margin, 1024, 190, 4096) * MARGIN_AT
    + Signed(F.percent, 512, 64, 1024) * RETURN_AT + Clamp(F.conf, 127) * CONF_AT
  return n1, n2, n3
end

local function Set(item, n1, n2, n3)
  Pages.Set(P1, item, n1)
  Pages.Set(P2, item, n2)
  Pages.Set(P3, item, n3)
end

-- Sets the flag on an item's first number, growing the arrays to reach a new item.
local function Flag(item, n1, flag)
  if item > Pages.Count(P1) then
    Set(item, n1 + flag, 0, 0)
  else
    Pages.Set(P1, item, n1 + flag)
  end
end

local function AddJobs()
  if freshTail >= freshHead and (not freshJob.life or freshJob.life.ended) then
    Work.Add(freshJob)
  end
  if (backTail >= backHead or sweepAsked) and (not backJob.life or backJob.life.ended) then
    backMade = 0
    Work.Add(backJob)
  end
end

function Index.Touch(item)
  local n1 = Pages.Get(P1, item) or 0
  if n1 % 2 == 1 and n1 % 4 < STALE then
    n1 = n1 + STALE
    Pages.Set(P1, item, n1)
  end
  if n1 % 8 < FRESH then
    Flag(item, n1, FRESH)
    freshTail = freshTail + 1
    fresh[freshTail] = item
  end
  AddJobs()
end

-- Marks a made item stale and queues it for the BACKGROUND job. One never made is found by the sweep.
local function Behind(item)
  local n1 = Pages.Get(P1, item) or 0
  if n1 % 2 == 0 then
    return
  end
  if n1 % 4 < STALE then
    n1 = n1 + STALE
  end
  if n1 % 16 < BACK then
    n1 = n1 + BACK
    backTail = backTail + 1
    back[backTail] = item
  end
  Pages.Set(P1, item, n1)
end

-- The items of each trader whose own figures moved since the table was last looked at.
local function Moved()
  for trader = 1, Traders.Count() do
    if TraderTable.Moved(trader) > seenTable then
      for i = 1, Traders.Items(trader, scratch) do
        Behind(scratch[i])
      end
      local gone = goneAt[trader]
      for i = 1, gone and #gone or 0 do
        Behind(gone[i])
      end
    end
  end
  seenTable = TraderTable.Version()
end

function Index.Check()
  if TraderTable.Version() ~= seenTable then
    Moved()
  end
  if Settings.Version() ~= seenSettings or Outside.Version() ~= seenOutside then
    seenSettings, seenOutside = Settings.Version(), Outside.Version()
    epoch = (epoch + 1) % EPOCHS
    sweepAsked = true
  end
end

function Index.Sweep()
  sweepAsked = true
  AddJobs()
end

local function IsStale(n1, n2)
  return n1 % 2 == 0 or n1 % 4 >= STALE or floor(n2 / EPOCH_AT) ~= epoch
end

function Index.Stale(item)
  Index.Check()
  return IsStale(Pages.Get(P1, item) or 0, Pages.Get(P2, item) or 0)
end

-- Notes the item under each trader it has a going at and no standing listing at.
local function Register(item)
  for i = 1, In.goings do
    local trader = In.goingTrader[i]
    if listedRun[trader] ~= run then
      local gone = goneAt[trader]
      if not gone then
        gone = {}
        goneAt[trader] = gone
      end
      local lo, hi = 1, #gone
      while lo <= hi do
        local mid = floor((lo + hi) / 2)
        if gone[mid] < item then
          lo = mid + 1
        else
          hi = mid - 1
        end
      end
      if gone[lo] ~= item then
        table.insert(gone, lo, item)
      end
    end
  end
end

function Index.Write(item, F)
  Index.Check()
  local n1, n2, n3 = Index.Codes(F)
  if n1 % BARE_AT >= GONE_AT then
    Register(item)
  end
  local was = Pages.Get(P1, item) or 0
  Set(item, n1 + was % 16 - was % 4, n2, n3)
  derived = derived + 1
end

-- Makes a stale item anew. Figures writes the codes as it makes them; where it answered from what it had just
-- made, they are written here.
local function Make(item, now)
  local before = derived
  local F = Figures.Of(item, now)
  if derived == before then
    Index.Write(item, F)
  end
end

-- Takes items from a queue until it is empty or the deadline: each loses its queue flag and is made anew where
-- it is still stale.
local function Drain(queue, head, tail, flag, now, deadline)
  while head <= tail do
    local item = queue[head]
    head = head + 1
    local n1 = Pages.Get(P1, item) or 0
    if n1 % (flag * 2) >= flag then
      n1 = n1 - flag
      Pages.Set(P1, item, n1)
    end
    if IsStale(n1, Pages.Get(P2, item) or 0) then
      Make(item, now)
      if Clock.Ms() >= deadline then
        break
      end
    end
  end
  return head
end

-- Whether the sweep makes the item anew: stale, old, or a listing of it ran out since it was made.
local function Due(n1, n2, hour)
  if IsStale(n1, n2) then
    return true
  end
  if (hour - floor(n1 / MADE_AT)) % MADE_HOURS >= SWEEP_H then
    return true
  end
  return n1 % 256 >= Index.HAS and floor(n2 / SOONEST_AT) % HOURS < hour
end

-- One piece of a round of the sweep. Returns true when the round is over.
local function SweepStep(now, deadline)
  local hour = floor((now - EPOCH) / 3600)
  local total = Items.Count()
  while sweepLeft > 0 do
    for _ = 1, sweepLeft < LOOKS and sweepLeft or LOOKS do
      local item = sweepAt
      sweepAt, sweepLeft = sweepAt % total + 1, sweepLeft - 1
      if Due(Pages.Get(P1, item) or 0, Pages.Get(P2, item) or 0, hour) then
        Make(item, now)
        break
      end
    end
    if Clock.Ms() >= deadline then
      return sweepLeft == 0
    end
  end
  return true
end

freshJob = { name = "index: items an event touched", label = "Updating prices", rank = Work.FRESH, step = function(_, deadline)
  Index.Check()
  freshHead = Drain(fresh, freshHead, freshTail, FRESH, Clock.Seconds(), deadline)
  if freshHead > freshTail then
    freshHead, freshTail = 1, 0
    return true
  end
  return false
end }

-- One step of the BACKGROUND job: the queue, then the sweep's round. Returns true when nothing is left.
local function Behindhand(now, deadline)
  backHead = Drain(back, backHead, backTail, BACK, now, deadline)
  if backHead <= backTail then
    return false
  end
  backHead, backTail = 1, 0
  if sweepAsked then
    sweepAsked, sweepLeft = false, Items.Count()
    sweepAt = sweepAt <= sweepLeft and sweepAt or 1
    sweepHour = floor(now / 3600)
  end
  if Clock.Ms() >= deadline and sweepLeft > 0 then
    return false
  end
  if not SweepStep(now, deadline) then
    return false
  end
  return not (sweepAsked or backTail >= backHead)
end

backJob = { name = "index: stale items", label = "Working out prices", rank = Work.BACKGROUND, step = function(job, deadline)
  Index.Check()
  local before = derived
  local over = Behindhand(Clock.Seconds(), deadline)
  backMade = backMade + derived - before
  if not over then
    return false
  end
  if backMade >= SAY_FROM then
    Log.Add("engine", "index: %.0f item(s) made anew in the background, %.1f s after the first was asked for; %.0f item(s) in all",
      backMade, (Clock.Ms() - job.life.addedMs) / 1000, Items.Count())
  end
  Signal.Emit("index settled")
  return true
end }

function Index.Pack()
  local texts, count = {}, Pages.Count(P1)
  for first = 1, count, A_TEXT do
    local n = 0
    for item = first, first + A_TEXT - 1 < count and first + A_TEXT - 1 or count do
      local n1, n2, n3 = Index.Get(item)
      n1 = n1 - n1 % 16 + n1 % 4
      n = Digits.Put(buf, n, floor(n1 / LOW5), 4)
      n = Digits.Put(buf, n, n1 % LOW5, 5)
      n = Digits.Put(buf, n, floor(n2 / LOW5), 4)
      n = Digits.Put(buf, n, n2 % LOW5, 5)
      n = Digits.Put(buf, n, floor(n3 / LOW5), 4)
      n = Digits.Put(buf, n, n3 % LOW5, 5)
    end
    texts[#texts + 1] = Digits.Text(buf, 1, n)
  end
  local n = 0
  for trader, gone in pairs(goneAt) do
    for i = 1, #gone do
      n = Digits.Put(buf, n, gone[i], 3)
      n = Digits.Put(buf, n, trader, 2)
      if n == PAIR * PAIRS then
        texts[#texts + 1] = Digits.Text(buf, 1, n)
        n = 0
      end
    end
  end
  if n > 0 then
    texts[#texts + 1] = Digits.Text(buf, 1, n)
  end
  return texts, count
end

-- The pairs Pack wrote after the numbers: each item is noted under the trader again, in rising order.
local function UnpackGone(texts, from)
  for t = from, #texts do
    local text = texts[t]
    for at = 1, #text, PAIR do
      local item, trader = Digits.Get3(text, at), Digits.Get2(text, at + 3)
      local gone = goneAt[trader]
      if not gone then
        gone = {}
        goneAt[trader] = gone
      end
      gone[#gone + 1] = item
    end
  end
  for _, gone in pairs(goneAt) do
    table.sort(gone)
  end
end

function Index.Unpack(texts, items, now)
  P1, P2, P3 = Pages.New(), Pages.New(), Pages.New()
  freshHead, freshTail, backHead, backTail, sweepLeft = 1, 0, 1, 0, 0
  for trader in pairs(goneAt) do
    goneAt[trader] = nil
  end
  TraderTable.At(now)
  seenTable = TraderTable.Version()
  Index.Check()
  local Get4, Get5 = Digits.Get4, Digits.Get5
  for item = 1, items do
    local text, at = texts[floor((item - 1) / A_TEXT) + 1], (item - 1) % A_TEXT * PACKED + 1
    local n1 = Get4(text, at) * LOW5 + Get5(text, at + 4)
    local n2 = Get4(text, at + 9) * LOW5 + Get5(text, at + 13)
    local n3 = Get4(text, at + 18) * LOW5 + Get5(text, at + 22)
    Set(item, n1, n2 % EPOCH_AT + epoch * EPOCH_AT, n3)
  end
  UnpackGone(texts, floor((items + A_TEXT - 1) / A_TEXT) + 1)
end

-- An event's first look of a clock hour asks for a round of the sweep.
local function Hourly()
  if floor(Clock.Seconds() / 3600) ~= sweepHour then
    sweepHour = floor(Clock.Seconds() / 3600)
    sweepAsked = true
  end
end

Signal.On("item touched", function(item)
  Hourly()
  Index.Touch(item)
end)

Signal.On("item folded", function(from, into)
  Index.Touch(from)
  Index.Touch(into)
end)

Signal.On("read ended", function()
  Hourly()
  Index.Check()
  AddJobs()
end)

Figures.Hear(Index.Write)

GM.Index = Index
