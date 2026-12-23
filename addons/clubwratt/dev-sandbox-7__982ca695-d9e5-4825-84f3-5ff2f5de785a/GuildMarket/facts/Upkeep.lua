-- Upkeep: the background work of the saved tree: the stores' merges, and retention.
--
--   Upkeep.Step(now, deadlineMs) -> finished
--                               the next piece of upkeep, or pieces until Clock.Ms() reaches the deadline; `now`
--                               is the calendar time retention compares with. The tree is written out as it
--                               returns. Finished: nothing is left to do now. In order:
--                                 1. a merge under way goes on, a block a piece
--                                 2. the store whose recent part holds the most adds and removals, once it
--                                    holds MERGE_AT (Merges: `least`), begins its merge; of a store that
--                                    retention names, that merge is its sweep (every block written anew, shedding
--                                    what is past its window)
--                                 3. once a day: the sweep of each store last swept three days ago or more
--   Upkeep.Merges(now, deadlineMs [, least]) -> finished
--                               the same, for pieces 1 and 2 alone: the merges, with none of the day's work; a
--                               store begins its merge once it holds `least` (default MERGE_AT)
--   Upkeep.Due(now)             whether a step has anything to do
--   Upkeep.Finish(now)          every piece to its end, at once (a test, an instrument)
--   Upkeep.Cost(now [, least]) -> bytes, name, waiting
--                               the most the merges a step may make take (RunsMerge.Cost): the largest store's
--                               merge of those due, holding `least` or more (with `now`: or whose sweep the day's
--                               work then makes), its name and how many records wait in it. They run one after
--                               another, each in the room the one before let go
--   Upkeep.Drop()               the merge upkeep began, let go where the job stepping it ended short of its end:
--                               the saved tree is as it was, and a later step begins it anew. A merge someone else
--                               began (a forget's, even one begun on a store whose merge upkeep began and the forget
--                               stepped to its end) is theirs to end, with its retention
--   Upkeep.MERGE_AT             8,000
--   Upkeep.MERGE_CAP            24,000: what a store holds before its merge begins past a UI load's start
--                               (capture/Upkeep says when that is)
--
-- What each store keeps is what the rule's windows read, and no more:
--   listings   until an hour past the listing's end. The trader is told how many were shed (Traders.AddShed), so
--              its next whole read counts them as there before and lapsed. A trader not read for 30 days (the longest a listing runs) is
--              dropped at a sweep: its listings, its counts and lists, its sellers' places. Never one a read holds
--              (Reads.Holds: open, or kept for its take-up), whenever that read began: it is not marked as the
--              sweep begins, and one marked whose read began since is not dropped as the sweep ends; what the
--              sweep shed of it is counted as any merge's shed, and the next sweep looks at it again
--   sales      every sale single, its time to the minute, until it is past 28 days and shed (the rule reads
--              sales back 28 days; the history reader asks the game for 28 days back). The day sums an earlier
--              build made of sales past 7 days are shed at the same age, so none is left 28 days after the last
--   goings     30 days: the window in which a going can count as a sale
--   kinds, forms, names, settled, sellers: merged, nothing shed (an item, once numbered, keeps its number)
--
-- A sweep's cost follows the store's size, and so does a merge's once a few thousand changes wait: they fall in most
-- blocks (MERGE_AT below). So the merge of a store that sheds is its sweep, and the day's work sweeps only a store no
-- merge has swept for three days; until its sweep a reader passes over a listing past its end.
--
-- A shed moves figures and marks nothing: it touches no item (Saved.Touch), so no kept number is made anew for it. A
-- sale still kept past its window has some weight in a price until it is shed, so a shed moves a few: on the owner
-- world (19,035 items, 2026-12-22) the sweep a day after the last shed 5,217 records and moved 30 prices and 5 deals,
-- three days after 15,556, 81 and 8. The index makes every item's numbers anew within a day, which carries those; a
-- row or a tooltip is made from the facts as they stand. To mark them here would make anew every item a record was
-- shed of.
--
-- What is saved, at world.upkeep: `day` (the last day whose work was done), `stage` (0: no day's work under way; else
-- the store it has reached), `sweptOn` (by store's name, the day of its last sweep), `swept` (the last day an earlier
-- build swept every store: what a store with no day of its own is taken to have). An earlier build's `item` and
-- `sweep` are left as they lie and read by nothing.
local GM = GuildMarket
local Clock = GM.Clock
local Runs = GM.Runs
local RunsMerge = GM.RunsMerge
local Saved = GM.Saved
local Listings = GM.Listings
local Sales = GM.Sales
local Goings = GM.Goings
local Sellers = GM.Sellers
local Traders = GM.Traders
local Reads = GM.Reads
local TraderTable = GM.TraderTable

local Upkeep = {}

-- How many adds and removals a store's recent part holds when its merge begins. Changes fall on items evenly, so a
-- merge writes nearly every block of the listings anew whatever waits, and the fewer merges the less garbage. Against
-- that, what waits is held: its text and two tables of numbers. Measured on the owner world on the Mac, 2026-12-22,
-- 280 trader reads over 28 UI loads, by Lua 5.1's sizes (held: all stores, on average as a UI load starts):
--    8,000   262 KB of merges' garbage a read, 0.9 MB held     16,000   177 KB, 1.5 MB
--   12,000   222 KB, 1.2 MB                                    20,000   140 KB, 1.6 MB, 3.5 MB at the most
-- One store's tables hold 0.5 MB at 8,000 waiting, 0.9 MB at 16,000 and 1.5 MB at 24,000: past some 18,000 the longer
-- one doubles. 8,000, since the pool's highest moment is what runs him out of memory: at 16,000 every UI load held
-- 2.3 MB more on the Mac (all collected, the mean of 14 loads), a merge came on top of that, and it saved 0.7 MB of
-- garbage a load.
Upkeep.MERGE_AT = 8000
-- Past a UI load's start a store's merge waits for the next, up to this many: a merge's texts are cut in a saved
-- block's sizes, which the console's pool gives back hardly at all (eso-addon-memory, Holes), so one begun near the
-- session's high stands as 4 to 6 MB more of it (console.log 103851, 107827: listings, +5.0 and +5.9 MB). What waits
-- here is at most about 0.45 MB of text and 1.55 MB of the two held tables.
Upkeep.MERGE_CAP = 24000

local MERGE_AT = Upkeep.MERGE_AT
local SWEEP_DAYS = 3
local TRADER_DAYS = 30
-- The stores retention sheds from (Retain): a merge of one is its sweep.
local SHEDS = { listings = true, sales = true, sums = true, goings = true, goingsBefore = true }

local state = nil             -- world.upkeep
local merging = nil           -- the store whose merge is under way: an entry of Saved.Stores()
local sweeping = nil          -- the day that merge began on, where it is a sweep: noted once it ends
local gone = {}               -- the traders the listings' sweep under way drops

-- The listings' merge has ended: the traders are told what it shed, and those dropped are emptied.
local function ListingsSwapped()
  for trader in pairs(gone) do
    if Reads.Holds(trader) then
      gone[trader] = nil
    end
  end
  for trader, count in pairs(Listings.Shed()) do
    if not gone[trader] then
      Traders.AddShed(trader, count)
      Traders.Counted(trader, -count, 0, 0)
    end
  end
  for trader in pairs(gone) do
    Traders.Drop(trader)
    Sellers.Drop(trader)
    gone[trader] = nil
    TraderTable.Stale()                    -- (it counts the lines let go: made anew before the next making reads them)
  end
  Listings.Retain(nil)
end

Saved.Part("upkeep", function(world)
  local saved = world.upkeep
  return saved == nil or (type(saved) == "table" and type(saved.day) == "number" and type(saved.stage) == "number")
end, function(world)
  world.upkeep = world.upkeep or { day = 0, swept = 0, stage = 0 }
  state = world.upkeep
  state.sweptOn = state.sweptOn or {}
  merging, sweeping = nil, nil
  for trader in pairs(gone) do
    gone[trader] = nil
  end
  Listings.Store().swapped = ListingsSwapped
end)

-- Sets what a store's merge sheds, as of `now` (nil: nothing); a sweep of the listings also drops the traders
-- long unread.
local function Retain(name, now, sweep)
  if name == "listings" then
    for trader in pairs(gone) do
      gone[trader] = nil
    end
    for trader = 1, sweep and Traders.Count() or 0 do
      local _, read = Traders.Info(trader)
      if read > 0 and read < now - TRADER_DAYS * 86400 and not Reads.Holds(trader) then
        gone[trader] = true
      end
    end
    Listings.Retain(now, gone)
  elseif name == "sales" or name == "sums" then
    Sales.Retain(now)
  elseif name == "goings" or name == "goingsBefore" then
    Goings.Retain(now)
  end
end

-- Begins the store's merge, a sweep or not. An empty store has none to begin: its sweep is over at once.
local function Begin(store, now, sweep)
  Retain(store.name, now, sweep)
  RunsMerge.Begin(store.runs, sweep, Upkeep)
  merging = Runs.Merging(store.runs) and store or nil
  sweeping = merging and sweep and Saved.Days(now) or nil
  if sweep and not merging then
    state.sweptOn[store.name] = Saved.Days(now)
  end
end

-- Whether the store was last swept SWEEP_DAYS ago or more.
local function SweepDue(store, now)
  return Saved.Days(now) >= (state.sweptOn[store.name] or state.swept or 0) + SWEEP_DAYS
end

-- The store whose recent part holds the most, where that is `least` (default MERGE_AT) or more; a store someone
-- else began to merge comes first.
local function Fullest(least)
  local stores, count = Saved.Stores()
  local most, pick = (least or MERGE_AT) - 1, nil
  for i = 1, count do
    local runs = stores[i].runs
    if Runs.Merging(runs) then
      return stores[i], true
    end
    local waiting = Runs.Waiting(runs)
    if waiting > most then
      most, pick = waiting, stores[i]
    end
  end
  return pick, false
end

-- The day's work: each store in turn, swept where that is due. Returns whether there was anything to do.
local function Daily(now)
  local today = Saved.Days(now)
  if state.stage == 0 then
    if today <= state.day then
      return false
    end
    state.stage = 1
  end
  local stores, count = Saved.Stores()
  if state.stage <= count then
    if SweepDue(stores[state.stage], now) then
      Begin(stores[state.stage], now, true)
    else
      state.stage = state.stage + 1     -- (swept: by this day's work, or by a merge since)
    end
    return true
  end
  state.stage, state.day = 0, today     -- (a stage past the last, as an earlier build's summing left it, ends too)
  return true
end

-- One piece of the merges: the merge under way goes on, or the fullest store begins its own. Returns whether
-- there was anything to do.
local function MergePiece(now, deadlineMs, least)
  if merging then
    if RunsMerge.Step(merging.runs, deadlineMs) then
      if sweeping then
        state.sweptOn[merging.name] = sweeping
      end
      merging, sweeping = nil, nil
    end
    return true
  end
  local store, begun = Fullest(least)
  if begun then
    merging, sweeping = store, nil
  elseif store then
    Begin(store, now, SHEDS[store.name])
  end
  return store ~= nil
end

-- Pieces of work until none is left or the deadline has come; the tree is written out as it returns.
local function Run(daily, now, deadlineMs, least)
  repeat
    if not (MergePiece(now, deadlineMs, least) or (daily and Daily(now))) then
      Saved.Flush()
      return true
    end
  until not deadlineMs or Clock.Ms() >= deadlineMs
  Saved.Flush()
  return false
end

function Upkeep.Step(now, deadlineMs)
  return Run(true, now, deadlineMs)
end

function Upkeep.Merges(now, deadlineMs, least)
  return Run(false, now, deadlineMs, least)
end

function Upkeep.Due(now)
  return merging ~= nil or Fullest() ~= nil or state.stage ~= 0 or Saved.Days(now) > state.day
end

function Upkeep.Cost(now, least)
  local stores, count = Saved.Stores()
  local most, name, waiting = 0, nil, 0
  for i = 1, count do
    local store = stores[i]
    local runs = store.runs
    if (now and SweepDue(store, now)) or Runs.Merging(runs) or Runs.Waiting(runs) >= (least or MERGE_AT) then
      local bytes = RunsMerge.Cost(runs)
      if bytes > most then
        most, name, waiting = bytes, store.name, Runs.Waiting(runs)
      end
    end
  end
  return most, name, waiting
end

function Upkeep.Drop()
  if merging and RunsMerge.Drop(merging.runs, Upkeep) then
    Retain(merging.name, nil, false)
  end
  merging, sweeping = nil, nil
end

function Upkeep.Finish(now)
  repeat until Upkeep.Step(now, nil)
end

GM.Upkeep = Upkeep
