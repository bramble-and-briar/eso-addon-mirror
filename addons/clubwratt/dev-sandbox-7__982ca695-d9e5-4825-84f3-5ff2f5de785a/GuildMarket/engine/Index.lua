-- Index: the only data derived for every item: three numbers an item, packed from small codes, that let a
-- Market reading find its candidates in one pass of numbers. The codes are hints for ordering and are never
-- shown: every figure a row shows is made by Figures.Of in the reading that hands the row over.
--
-- The three numbers of an item, each a whole number under 2^53 (the fields from the lowest up, with their sizes):
--   n1   flags 256 (Index.MADE, STALE, FRESH, BACK, DEAL, FAST, SCALP, HAS) . category 16 (its slot, base/Categories:
--        every retired category one) . the hour it was made
--        1,024 (hours since 2026, modulo) . the count of listings 4,096 . the Sells sort 8,192 (tier x 1,024 + a
--        deal's return) . 1 where it has a going at a trader it has no standing listing at . the class of its
--        facts 16 (the listings standing, the sales known and the goings, F.count + F.known + F.goings, as the
--        whole number of bits that holds them: what its making costs, for the scheduler) . 1 where the game was
--        never asked its category (Index.BARE_AT, the highest field: n1 >= Index.BARE_AT says so)
--   n2   when the representative was put up 2^17 (hours since 2026) . the soonest end 2^17 (hours) . its price for
--        one 4,096 (a log scale of 0.7% a step) . the versions it was made under 128
--   n3   when it was last seen 2^22 (minutes since 2026) . its margin 8,192 . its return 2,048 . the confidence 128
-- Times are kept, never ages, so a code does not move with the clock. A code never orders two items against their
-- true figures: equal figures have equal codes, and a greater figure no lesser code. Never made is 0, 0, 0.
-- Beside them, a fourth number an item: where a trader's Browse tab files it (Figures' `filed`) plus 1, written
-- at each making as the three are; 0 where it was not made in this UI load. It is no code of a sort: a Market
-- reading by the trader's categories passes over it as it passes the category's slot (16 bytes an item, about
-- 0.4 MB at 25,000 items).
--
-- The numbers are made in a UI load and held in memory; engine/IndexKept keeps a copy of them in the saved tree so
-- that the Market is in order at once after the next UI load. What is kept of an item's numbers (Index.Kept) is
-- all but what only the UI load that made them can read: the queues' flags and the versions; the mark STALE is
-- kept where the item was stale as the copy was written. Numbers taken back (Index.Take) are of one of two kinds:
--   trusted   where engine/IndexKept found the copy written settled under the same version and
--             outside table, under SWEEP_H hours ago, and nothing named the item since: they carry TRUSTED in
--             place of the versions while Index.Trust's versions stand, and the sweep makes them anew only where it
--             would have made them had the UI not loaded (made SWEEP_H hours ago, a listing run out, a mark, moved
--             versions). The same facts, settings, outside table and clock give the same numbers, so these equal a
--             making from nothing; what the clock alone moves while the game is closed reaches them within a day,
--             as it reaches every item within a UI load
--   hints     any other: they carry the versions of no UI load, 0, and are made anew by the sweep
-- Either kind stays stale to Index.Stale until it is made in this UI load: what Index.Stale says is unchanged.
--
--   Write(item, F), local        sets the item's codes from the record Figures.Of made (Figures calls it after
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
--   Index.Bit(n1, flag)          true where the flag is set;  Index.Category(n1): the category's slot
--   Index.Pages() -> P1, P2, P3, P4   the `Pages` arrays by item number, for a reading's pass: the three numbers,
--                                and the filing (P4: Figures' filed + 1, 0 where not made in this UI load)
--   Index.Epoch() -> epoch, trusted   the number the versions standing have in n2: 1 to 126, never 0 (numbers
--                                kept as hints) nor TRUSTED (127); and the number trusted numbers carry while they
--                                stand as made under them (TRUSTED), else -1
--   Index.Kept(item) -> k1, k2, k3   what is kept of the item's numbers across a UI load; 0, 0, 0 never made
--   Index.Take(item, k1, k2, k3, trusted) -> true, false or nothing   gives an item not made in this UI load the
--                                numbers kept of it before: as trusted where `trusted`, they were not kept STALE
--                                and the item has no going at a trader it is not listed at (the traders' lists
--                                of those are made by its making), true; else as a hint, marked where it was kept
--                                so, false; one made already keeps its own (nothing)
--   Index.Trust()                numbers taken from now on as trusted stand under the versions standing
--   Index.FigureSettings() -> n  a number that moves with every change of a setting the figures read (Figures.SETTINGS;
--                                every setting where Figures names none) and as a saved tree opens: the versions'
--                                settings part. A setting no figure reads (a scan's, the work switch) makes nothing stale
--   Index.Mark(trader)           marks every item the trader lists stale and queues it, as a move of its own
--                                figures does (the BACKGROUND job begins at the next need, as after such a move)
--   Index.Settled()              true where no item is stale by its versions: a round of the sweep that began
--                                under the versions standing has ended (whether the job that ran it was added for
--                                it or was under way already, a trader's marks before it)
--   Index.Hear(fn)               fn(item) is called whenever a making or a mark changed what is kept of an
--                                item's numbers; fn(item, true) where the item's facts moved (a touch, a fold);
--                                fn(nil, trader) where a read of the trader ended or its own figures moved after
--                                the table's first look in the UI load; fn() where a version moved (a setting the
--                                figures read, the outside table after the first look): every item at once.
--                                Nothing: no one hears, and a making compares nothing
--   Index.KEPT                   the number of the form Index.Kept gives: raised whenever a field of the three
--                                numbers moves or changes its scale, so numbers kept by another form are let go
--   Index.Stale(item)            true where the item was never made, an event marked it, or its codes were made
--                                under settings or an outside table that moved
--   Index.Touch(item)            marks the item stale and queues it for the next frames (rank FRESH); before the
--                                session's first need (Index.Sweep) it is only marked, and nothing runs
--   Index.Check()                notices a moved version: the settings' or the outside table's makes every item
--                                stale (a new epoch) and asks for the sweep at once; a trader whose own figures
--                                moved (its rank by a twentieth, its turnover, its place) makes stale the items
--                                it lists and those with a going at it (queued, rank BACKGROUND). A figure of the
--                                traders' table that every item shares (the median turnover, the counts of
--                                traders watched, the player's guilds) makes nothing stale when it moves: a row
--                                shown is always made fresh, so only the order's hints age, and the sweep, which
--                                makes anew every item made SWEEP_H hours ago or more, carries the move within
--                                a day
--   Index.Sweep()                a list ordered by the index is wanted (a Market reading: the need): the first of
--                                a session begins the sweep, and a later one begins the round that came due
--                                since (the hour's, a moved version's). The sweep is one look at every item's
--                                numbers, making anew those never made, kept from before the UI load, marked,
--                                made under other versions, made over SWEEP_H hours ago, or whose soonest end
--                                has passed. It is the one piece of work that follows the size of the store,
--                                and runs at rank BACKGROUND. Nothing else begins it: a UI load makes no item,
--                                and nothing is priced in a session he never shops in (James, 2026-12-09)
--   Index.Sweeping()             true while a round of the sweep is asked for or under way
--   Index.Derived()              how many times codes were written since the add-on loaded
--   Index.Reset(now)             the index as at a UI load with nothing kept, every item never made (for the
--                                tests)
--
-- A read of a trader moves when its listings were last seen and touches none of them, yet the chance of a going of
-- the same item at any trader reads how long they stood: engine/ReadWalk says which items such a read moves, and the
-- FRESH job walks them, ahead of its own items, marking each stale for the BACKGROUND job.
--
-- What starts the work: from the session's first need on, "item touched" and "item folded" queue their items and
-- add the FRESH job; "read ended" runs Check and adds the BACKGROUND job where anything waits; a moved version or a
-- clock hour turned since the last round makes a round due, which the next need begins. A job ends when its queue is
-- empty: none waits. "index settled" (swept) is emitted as the BACKGROUND job ends; swept is true where a round of
-- the sweep ran in it (every item was looked at, and made anew where due), false where it only made what a
-- trader's move had queued.
--
-- Where the work has only a light share of the frame (the world, a menu of the game's: Work's LIGHT) the two jobs
-- go on with the items whose making fits it and set the others aside (Work.Fits, by the item's units at the rate
-- its makings have shown), each marked stale; they are made at the next trader's screen or screen of the add-on's
-- (Work.DOING), where a long frame is his own choice. The BACKGROUND job's line says how many were set aside.
--
-- A read (a scan's, a search's) is counted while it is open: the items its pages and its end queued, those the FRESH
-- job priced, of these the deals, and the most still waiting as a burst of touches (a page) came. The BACKGROUND
-- job's next line carries the last read's counts once, so an export says whether the pricing kept up with the pages.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Pages = GM.Pages
local Work = GM.Work
local Saved = GM.Saved
local Settings = GM.Settings
local Outside = GM.Outside
local Items = GM.Items
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local Evidence = GM.Evidence
local Chance = GM.Chance
local Figures = GM.Figures
local Reads = GM.Reads
local Listings = GM.Listings
local Sales = GM.Sales
local Goings = GM.Goings
local ReadWalk = GM.ReadWalk
local IndexRate = GM.IndexRate

local Index = {}

Index.MADE, Index.STALE, Index.FRESH, Index.BACK = 1, 2, 4, 8
Index.DEAL, Index.FAST, Index.SCALP, Index.HAS = 16, 32, 64, 128
Index.BARE_AT = 2 ^ 52
Index.KEPT = 2
Index.SWEEP_H = 24              -- the sweep makes anew what was made this many hours ago or more

local MADE, STALE, FRESH, BACK = 1, 2, 4, 8
local CATEGORY_AT, MADE_AT, COUNT_AT, SALES_AT, GONE_AT, COST_AT, BARE_AT = 2 ^ 8, 2 ^ 12, 2 ^ 22, 2 ^ 34, 2 ^ 47, 2 ^ 48,
  2 ^ 52
local SOONEST_AT, LO_AT, EPOCH_AT = 2 ^ 17, 2 ^ 34, 2 ^ 46
local MARGIN_AT, RETURN_AT, CONF_AT = 2 ^ 22, 2 ^ 35, 2 ^ 46
local HOURS, MINUTES, MADE_HOURS, EPOCHS = 2 ^ 17, 2 ^ 22, 1024, 128
local TRUSTED = EPOCHS - 1     -- the versions' number of numbers taken back as trusted (Index.Take)
local BASE = 8                -- the units of what any making costs, beside its facts (Units)
local SAY_FROM = 100          -- the BACKGROUND job writes its line where it made this many items anew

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
local SLOT = GM.Categories.SLOT
local EPOCH = Saved.EPOCH
local In = Evidence.In

Signal.Declare("index settled")
Signal.Declare("index begun")   -- (sweep): the BACKGROUND job added; sweep true where a round of the sweep is asked

local P1, P2, P3, P4 = Pages.New(), Pages.New(), Pages.New(), Pages.New()
local ignored = 0            -- changes of a setting no figure reads (Figures.SETTINGS), left out of the versions
-- The versions standing, those trusted numbers stand under (Index.Trust), those the round under way began under and
-- those of the last round to end (Index.Settled).
local epoch, trustEpoch, roundEpoch, settledEpoch = 0, -1, -1, -1
local seenSettings, seenOutside, seenTable, tableMade = -1, -1, 0, false   -- (tableMade: a trader moved once)
local derived = 0
local heard = nil          -- Index.Hear's function
-- The two queues: items in the order they were marked, read from `head`.
local fresh, back = { head = 1, tail = 0 }, { head = 1, tail = 0 }
-- The sweep: the next item to look at, how many are left of the round, whether a round is asked for (begins now),
-- whether one is due (begins at the next need), and whether a need came this session.
local sweepAt, sweepLeft, sweepAsked, sweepHour, sweepDue, needed = 1, 0, false, -1, false, false
-- By trader: the items with a going at it and no standing listing there, in rising order.
local goneAt = {}
local listedRun, run = {}, 0
local scratch = {}
local freshJob, backJob
-- The items set aside in a light place, each once, in the order they were met.
local aside, isAside, asideCount, asideSaid = {}, {}, 0, 0
local backMade = 0
local backMost = 0          -- the most the BACKGROUND job had left to look at since it was added
-- Why the sweep made items anew since the BACKGROUND job was added, counted by reason, for its line.
local DUE_NEVER, DUE_MARKED, DUE_VERSIONS, DUE_OLD, DUE_ENDED, DUE_KEPT = 1, 2, 3, 4, 5, 6
local dueWhy = { 0, 0, 0, 0, 0, 0 }
local deals = 0            -- the deals Make has made since the add-on loaded
-- The open read's counts (queued by its pages, priced while it ran, deals of those), and the last read's as it ended.
-- `burst` is true until the first touch after a FRESH step: a touch that finds it false begins a burst.
local readQueued, readPriced, readDeals, readWaiting, burst = 0, 0, 0, 0, false
local lastQueued, lastPriced, lastDeals, lastWaiting, lastTrader = nil, 0, 0, 0, 0

function Index.Pages()
  return P1, P2, P3, P4
end

function Index.Epoch()
  return epoch, trustEpoch == epoch and TRUSTED or -1
end

function Index.Derived()
  return derived
end

function Index.Hear(fn)
  heard = fn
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
  local n1 = flags + (SLOT[F.category] or 0) * CATEGORY_AT + floor((F.now - EPOCH) / 3600) % MADE_HOURS * MADE_AT
    + Clamp(F.count, 4095) * COUNT_AT + (F.tier * 1024 + Scale(percent, 512, 64, 1023)) * SALES_AT
    + (F.goings > 0 and GoneElsewhere() or 0) * GONE_AT + IndexRate.Class(F.count + F.known + F.goings + (Chance.Measured(In) and Chance.Visits() or 0)) * COST_AT
    + (F.bare == 1 and BARE_AT or 0)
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

-- Whether numbers carrying the versions' number `e` were made under the versions standing.
local function Current(e)
  return e == epoch or (e == TRUSTED and trustEpoch == epoch)
end

-- What is kept of three numbers across a UI load: the flags of what the item is, STALE where it is marked or holds
-- a hint, the hour made, the codes and the times. (Stale by versions that moved is the whole copy's: Index.Settled.)
local function Kept(n1, n2, n3)
  if n1 % 2 == 0 then
    return 0, 0, 0
  end
  local stale = n1 % 4 >= STALE or n2 < EPOCH_AT
  return n1 - n1 % 16 + MADE + (stale and STALE or 0), n2 % EPOCH_AT, n3
end

function Index.Kept(item)
  return Kept(Pages.Get(P1, item) or 0, Pages.Get(P2, item) or 0, Pages.Get(P3, item) or 0)
end

function Index.Take(item, k1, k2, k3, trusted)
  local was = Pages.Get(P1, item) or 0
  if was % 2 == 0 and k1 % 2 == 1 then
    trusted = trusted == true and k1 % 4 < STALE and floor(k1 / GONE_AT) % 2 == 0    -- (gone elsewhere: Register)
    local marked = k1 % 4 >= STALE and was % 4 < STALE and STALE or 0
    Set(item, k1 - k1 % 16 + MADE + was % 16 + marked, k2 % EPOCH_AT + (trusted and TRUSTED * EPOCH_AT or 0), k3)
    return trusted
  end
end

function Index.Trust()
  Index.Check()
  trustEpoch = epoch
end

function Index.Settled()                 -- (as of the last Index.Check: IndexKept.Write calls it first)
  return settledEpoch == epoch
end

-- What is kept of the item's numbers changed, or a fact or a version moved (Index.Hear): whoever keeps them hears it.
local function Heard(item, also)
  if heard then
    heard(item, also)
  end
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
  if (fresh.tail >= fresh.head or ReadWalk.Waiting()) and (not freshJob.life or freshJob.life.ended) then
    Work.Add(freshJob)
  end
  if (back.tail >= back.head or sweepAsked) and (not backJob.life or backJob.life.ended) then
    backMade, backMost, backJob.progress, backJob.swept = 0, 0, nil, false
    for why = 1, #dueWhy do
      dueWhy[why] = 0
    end
    Work.Add(backJob)
    Signal.Emit("index begun", sweepAsked)
  end
end

function Index.Touch(item)
  Heard(item, true)
  local n1 = Pages.Get(P1, item) or 0
  if n1 % 2 == 1 and n1 % 4 < STALE then
    n1 = n1 + STALE
    Pages.Set(P1, item, n1)
    Heard(item)
  end
  if needed and n1 % 8 < FRESH then
    Flag(item, n1, FRESH)
    fresh.tail = fresh.tail + 1
    fresh[fresh.tail] = item
    if Reads.Open() then
      local waiting = burst and 0 or fresh.tail - fresh.head      -- (the item just queued left out)
      readQueued, readWaiting, burst = readQueued + 1, waiting > readWaiting and waiting or readWaiting, true
    end
  end
  AddJobs()
end

-- Marks a made item stale and queues it for the BACKGROUND job. One never made in this UI load (it has no numbers,
-- or those kept from before it as hints) is found by the sweep. (What moved is heard of the trader: its read's end
-- or its move.)
local function Behind(item)
  local n1 = Pages.Get(P1, item) or 0
  if n1 % 2 == 0 or (Pages.Get(P2, item) or 0) < EPOCH_AT then
    return
  end
  if n1 % 4 < STALE then
    n1 = n1 + STALE
    Heard(item)
  end
  if n1 % 16 < BACK then
    n1 = n1 + BACK
    back.tail = back.tail + 1
    back[back.tail] = item
  end
  Pages.Set(P1, item, n1)
end

function Index.Mark(trader)
  for i = 1, Traders.Items(trader, scratch) do
    Behind(scratch[i])
  end
end

-- The items of each trader whose own figures moved since the table was last looked at.
local function Moved()
  local tell = tableMade                   -- (the table's first making in a UI load moves nothing: digests tell)
  for trader = 1, Pages.Count(P1) > 0 and Traders.Count() or 0 do    -- (no item holds numbers yet: none to mark)
    if TraderTable.Moved(trader) > seenTable then
      if tell then
        Heard(nil, trader)
      end
      tableMade = true
      Index.Mark(trader)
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
  if Index.FigureSettings() ~= seenSettings or Outside.Version() ~= seenOutside then
    if seenSettings ~= -1 then
      Heard()
    end
    seenSettings, seenOutside = Index.FigureSettings(), Outside.Version()
    epoch = epoch % (EPOCHS - 2) + 1        -- (never 0 nor TRUSTED: the versions of numbers kept from before)
    sweepDue = true
  end
end

function Index.FigureSettings()
  return Settings.Version() - ignored
end

function Index.Sweeping()
  return sweepAsked or sweepLeft > 0
end

function Index.Sweep()
  Index.Check()
  if sweepDue or not needed or floor(Clock.Seconds() / 3600) ~= sweepHour then
    sweepAsked, sweepDue = true, false
  end
  needed = true
  AddJobs()
end

local function IsStale(n1, n2)
  return n1 % 2 == 0 or n1 % 4 >= STALE or not Current(floor(n2 / EPOCH_AT))
end

-- (Numbers taken back stay stale here, trusted or not: the meaning other layers read is that of a making in this
-- UI load.)
function Index.Stale(item)
  Index.Check()
  local n1, n2 = Pages.Get(P1, item) or 0, Pages.Get(P2, item) or 0
  return IsStale(n1, n2) or floor(n2 / EPOCH_AT) == TRUSTED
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

local function Write(item, F)
  Index.Check()
  local n1, n2, n3 = Index.Codes(F)
  if floor(n1 / GONE_AT) % 2 == 1 then
    Register(item)
  end
  local was = Pages.Get(P1, item) or 0
  local a1, a2, a3 = 0, 0, 0
  if heard then
    a1, a2, a3 = Kept(was, Pages.Get(P2, item) or 0, Pages.Get(P3, item) or 0)
  end
  Set(item, n1 + was % 16 - was % 4, n2, n3)
  Pages.Set(P4, item, F.filed + 1)
  derived = derived + 1
  if heard then
    local b1, b2, b3 = Kept(n1, n2, n3)
    if a1 ~= b1 or a2 ~= b2 or a3 ~= b3 then
      heard(item)
    end
  end
end

-- Makes a stale item anew. Figures writes the codes as it makes them; where it answered from what it had just
-- made, they are written here.
local function Make(item, now)
  local before = derived
  local F = Figures.Of(item, now)
  if derived == before then
    Write(item, F)
  end
  deals = deals + F.deal
end

-- The size of an item's making, in units for the scheduler, plus BASE for what every making costs: its facts when
-- it was last made, as COST's class (2 to the class: the listings standing, the sales known, the goings); for an
-- item never made (the session's first pricing), its listings and single sales counted now, which costs a part of
-- what the making reads again.
local function Units(item)
  local n1 = Pages.Get(P1, item) or 0
  if n1 % 2 == 0 then
    return BASE + Listings.Open(item) + Sales.Open(item)
  end
  return BASE + 2 ^ (floor(n1 / COST_AT) % 16)
end

-- Takes the next item off a queue that is still stale, each taken losing its queue flag; nil where none is left.
local function Take(queue, flag)
  local head, tail = queue.head, queue.tail
  while head <= tail do
    local item = queue[head]
    head = head + 1
    local n1 = Pages.Get(P1, item) or 0
    if n1 % (flag * 2) >= flag then
      n1 = n1 - flag
      Pages.Set(P1, item, n1)
    end
    if IsStale(n1, Pages.Get(P2, item) or 0) then
      queue.head = head
      return item
    end
  end
  queue.head = head
  return nil
end

-- Whether the sweep makes the item anew, and why: never made, kept from before the UI load, marked, made under
-- other versions, old, or a listing of it ran out since it was made (DUE_* below: its soonest end stands no more by
-- Listings.Stands, so from the hour it ends); nil where it does not.
local function Due(n1, n2, now)
  local hour = floor((now - EPOCH) / 3600)
  if n1 % 2 == 0 then
    return DUE_NEVER
  elseif n2 < EPOCH_AT then
    return DUE_KEPT
  elseif n1 % 4 >= STALE then
    return DUE_MARKED
  elseif not Current(floor(n2 / EPOCH_AT)) then
    return DUE_VERSIONS
  elseif (hour - floor(n1 / MADE_AT)) % MADE_HOURS >= Index.SWEEP_H then
    return DUE_OLD
  elseif n1 % 256 >= Index.HAS and not Listings.Stands(EPOCH + floor(n2 / SOONEST_AT) % HOURS * 3600, now) then
    return DUE_ENDED
  end
  return nil
end

-- The sweep's next item looked at, and why it is due; nil where it is not (the round goes on). A look is a piece
-- of its own, so the scheduler looks at the clock after each.
local function Look()
  if sweepLeft <= 0 then
    return nil
  end
  local item = sweepAt
  sweepAt, sweepLeft = sweepAt % Items.Count() + 1, sweepLeft - 1
  local why = Due(Pages.Get(P1, item) or 0, Pages.Get(P2, item) or 0, Clock.Seconds())
  if why then
    return item, why
  end
  return nil
end

-- (No label: it follows a scan or the guilds' history, which the bar names.) A piece is one item made anew.
freshJob = { name = "index: items an event touched", rank = Work.FRESH, pending = nil }
-- An item's units are counted once while it waits to be made (counting a never-made item's opens its runs).
local function Weight(job, item)
  if not item then
    return 1                                 -- (a piece of looking)
  elseif item ~= job.weighed then
    job.weighed, job.units = item, Units(item)
  end
  return job.units
end

-- Whether the item's making fits where he is; one that does not is set aside, marked stale.
local function Fits(job, item)
  local units = Weight(job, item)
  if Work.Fits(IndexRate.Ms(units)) then
    return true
  end
  job.weighed = nil
  local n1 = Pages.Get(P1, item) or 0
  if n1 % 2 == 1 and n1 % 4 < STALE then
    Pages.Set(P1, item, n1 + STALE)
    Heard(item)
  end
  if not isAside[item] then
    asideCount, asideSaid = asideCount + 1, asideSaid + 1
    aside[asideCount], isAside[item] = item, true
  end
  return false
end

-- An item is judged as it is about to be made, at every weighing: one weighed at a trader's screen and left for the
-- next frame is judged again where he is then (he may have left for the world).
function freshJob.weigh(job)
  if ReadWalk.Waiting() then
    return Weight(job, nil)                  -- (a piece of the walk: a piece of looking)
  end
  local item = job.pending or Take(fresh, FRESH)
  job.pending = item and Fits(job, item) and item or nil   -- (one set aside is a piece of looking)
  return Weight(job, job.pending)
end
function freshJob.each(job)
  if ReadWalk.Waiting() then
    if ReadWalk.Step(Behind) then
      AddJobs()                              -- (what it marked waits for the BACKGROUND job)
    end
    return false
  end
  burst = false
  local item = job.pending                   -- (what its weighing took: a piece is never other than weighed)
  job.pending, job.weighed = nil, nil
  if item then
    local made, dealt, began = derived, deals, Clock.Ms()
    Make(item, Clock.Seconds())
    IndexRate.Took(job.units, Clock.Ms() - began)
    if Reads.Open() then
      readPriced, readDeals = readPriced + derived - made, readDeals + deals - dealt
    end
    return false
  elseif fresh.head <= fresh.tail then
    return false                             -- (the item taken was set aside: a piece of looking)
  end
  fresh.head, fresh.tail = 1, 0
  return true
end

-- A piece of the BACKGROUND job: an item off its queue made anew, else the sweep's next item due (a round begun
-- where one is asked for), else a piece of looking. True when nothing is left.
backJob = { name = "index: stale items", label = "Deriving prices", rank = Work.BACKGROUND, pending = nil, why = nil,
  swept = false }
local function Next(job)
  if job.pending then
    return job.pending
  end
  job.pending, job.why = Take(back, BACK), nil
  if job.pending then
    return job.pending
  end
  if sweepAsked then
    job.swept = true                         -- (the round's versions: Index.Settled once it ends)
    sweepAsked, sweepLeft, roundEpoch = false, Items.Count(), epoch
    sweepAt = sweepAt <= sweepLeft and sweepAt or 1
    sweepHour = floor(Clock.Seconds() / 3600)
  end
  if sweepLeft > 0 then
    job.pending, job.why = Look()
  end
  return job.pending
end
function backJob.weigh(job)          -- (judged at every weighing, as the FRESH job's)
  local item = Next(job)
  if item and not Fits(job, item) then
    job.pending, job.why, item = nil, nil, nil       -- (one set aside is a piece of looking)
  end
  return Weight(job, item)
end
function backJob.each(job)
  local item, why = job.pending, job.why     -- (what its weighing found: a piece is never other than weighed)
  job.pending, job.why, job.weighed = nil, nil, nil
  if item then
    if why then
      dueWhy[why] = dueWhy[why] + 1
    end
    local began = Clock.Ms()
    Make(item, Clock.Seconds())
    IndexRate.Took(job.units, Clock.Ms() - began)
    backMade = backMade + 1
  end
  -- How far it is: what is left to look at, of the most there was to look at since the job began.
  local left = back.tail - back.head + 1 + sweepLeft + (sweepAsked and Items.Count() or 0)
  if left > backMost then
    backMost = left
  end
  job.progress = backMost > 0 and 1 - left / backMost or nil
  if item or sweepLeft > 0 or sweepAsked or back.head <= back.tail then
    return false
  end
  back.head, back.tail = 1, 0
  if backMade >= SAY_FROM then
    Log.Add("engine N01", "index: %.0f item(s) made anew in the background, %.1f s after the first was asked for; %.0f " ..
      "item(s) in all; the sweep made %.0f never made since the UI loaded, %.0f kept from before it, %.0f marked, " ..
      "%.0f made under other settings or another outside table, %.0f made a day ago or more, %.0f with a listing " ..
      "run out; %.0f too long for a light frame set aside since the last such line, %.0f waiting now for a trader's " ..
      "screen or the add-on's%s", backMade, (Clock.Ms() - job.life.addedMs) / 1000, Items.Count(), dueWhy[DUE_NEVER],
      dueWhy[DUE_KEPT], dueWhy[DUE_MARKED], dueWhy[DUE_VERSIONS], dueWhy[DUE_OLD], dueWhy[DUE_ENDED], asideSaid, asideCount,
      lastQueued and string.format(
      "; the last read, of %s, asked %.0f pricing(s): %.0f made while it ran (%.0f of a deal), at most %.0f " ..
      "still waiting as a page's came", lastTrader > 0 and select(2, Traders.Guild(lastTrader)) or "?", lastQueued, lastPriced,
      lastDeals, lastWaiting) or "")
    lastQueued, asideSaid = nil, 0
  end
  settledEpoch = job.swept and roundEpoch or settledEpoch
  Signal.Emit("index settled", job.swept)
  return true
end

-- The index as at a UI load with nothing kept: no item made, nothing queued (for the tests).
function Index.Reset(now)
  P1, P2, P3, P4 = Pages.New(), Pages.New(), Pages.New(), Pages.New()
  fresh.head, fresh.tail, back.head, back.tail, sweepLeft = 1, 0, 1, 0, 0
  freshJob.pending, backJob.pending = nil, nil
  sweepAsked, sweepDue, needed, sweepHour = false, false, false, -1
  readQueued, readPriced, readDeals, readWaiting, burst, lastQueued = 0, 0, 0, 0, false, nil
  aside, isAside, asideCount, asideSaid = {}, {}, 0, 0
  IndexRate.Reset()
  trustEpoch, roundEpoch, settledEpoch, tableMade = -1, -1, -1, false
  for trader in pairs(goneAt) do
    goneAt[trader] = nil
  end
  ReadWalk.Reset()
  TraderTable.At(now)
  seenTable = TraderTable.Version()
  Index.Check()
end

Signal.On("item touched", Index.Touch)

-- (Every setting moves the versions where Figures names none it reads.)
Signal.On(Settings.CHANGED, function(name)
  local read = Figures.SETTINGS
  local figure = not read
  for i = 1, read and #read or 0 do
    figure = figure or read[i] == name
  end
  ignored = ignored + (figure and 0 or 1)
  if figure then
    Heard()                          -- (the copy kept is no longer of these settings)
  end
end)

-- At a trader's screen or a screen of the add-on's the items set aside are queued for the BACKGROUND job.
Signal.On(Work.DOING, function(what)
  if what ~= Work.TRADING or asideCount == 0 then
    return
  end
  for i = 1, asideCount do
    local item = aside[i]
    local n1 = Pages.Get(P1, item) or 0
    aside[i], isAside[item] = nil, nil
    if n1 % 16 < BACK then
      Flag(item, n1, BACK)
      back.tail = back.tail + 1
      back[back.tail] = item
    end
  end
  asideCount = 0
  AddJobs()
end)

Signal.On("item folded", function(from, into)
  Index.Touch(from)
  Index.Touch(into)
end)

Signal.On("read ended", function(guildId, whole, _, _, _, stayed, covered)
  lastQueued, lastPriced, lastDeals, lastWaiting = readQueued, readPriced, readDeals, readWaiting
  lastTrader = Traders.Number(guildId) or 0
  if lastTrader > 0 then
    Heard(nil, lastTrader)
    ReadWalk.Ended(lastTrader, whole, stayed, covered)
  end
  readQueued, readPriced, readDeals, readWaiting = 0, 0, 0, 0
  Index.Check()
  AddJobs()
end)

Figures.Hear(Write)

GM.Index = Index
