-- Upkeep: the background work of the saved tree: the stores' merges, and retention.
--
--   Upkeep.Step(now, deadlineMs) -> finished
--                               the next piece of upkeep, or pieces until Clock.Ms() reaches the deadline; `now`
--                               is the calendar time retention compares with. The tree is written out as it
--                               returns. Finished: nothing is left to do now. In order:
--                                 1. a merge under way goes on, a block a piece; a stretch of blocks at a time takes
--                                    its place in the saved tree (data/RunsMerge)
--                                 2. the store whose recent part holds the most adds and removals, once it
--                                    holds MERGE_AT (Merges: `least`), begins its merge; of a store that
--                                    retention names, that merge is its sweep (every record looked at, those past
--                                    their window shed)
--                                 3. once a day: the sweep of each store last swept three days ago or more
--   (`may`, the last argument of Step and Merges: asked before a merge begins; where it says no, the work left waits)
--   Upkeep.Merges(now, deadlineMs [, least]) -> finished
--                               the same, for pieces 1 and 2 alone: the merges, with none of the day's work; a
--                               store begins its merge once it holds `least` (default MERGE_AT)
--   Upkeep.Due(now)             whether a step has anything to do
--   Upkeep.Overdue(now)         whether the day's work was last done OVERDUE_DAYS ago or more (false of a tree it was
--                               never done for)
--   Upkeep.Finish(now)          every piece to its end, at once (a test, an instrument)
--   Upkeep.Cost(now [, least]) -> bytes, name, waiting
--                               the text the largest of the merges a step may make makes in all (RunsMerge.Cost): of
--                               the stores due, holding `least` or more (with `now`: or whose sweep the day's work then
--                               makes), its name and how many records wait in it
--   Upkeep.Drop()               the merge upkeep began, let go where the job stepping it ended short of its end:
--                               what it folded stays folded, the rest waits, and a later step begins again with that.
--                               A merge someone else began is theirs to end
--   Upkeep.MERGE_AT             8,000
--   Upkeep.MERGE_CAP            24,000: what a store holds before its merge begins past a UI load's start
--                               (capture/Upkeep says when that is)
--
-- What each store keeps is what the rule's windows read, and no more. A store brings its own retention (Saved.Store); the
-- listings' is here:
--   listings   until an hour past the listing's end. The trader is told how many were shed (Traders.AddShed) in the very
--              step that takes them out of the saved tree, so its count is what stands whenever the tree is saved, and
--              its next whole read counts them as there before and lapsed. A trader not read for 30 days (the longest a listing runs) is
--              dropped at a sweep: its counts and lists, its sellers' places; its listings have run out by then, and one the
--              sweep keeps a listing of was read since (a scan the UI went from in the middle has ended no read, so its
--              read time is the one before): it stays. Never one a read holds
--              (Reads.Holds: open, or kept for its take-up), whenever that read began: it is not marked as the
--              sweep begins, and one marked is not dropped as the sweep ends where a read of it is open or kept then,
--              or ended since; the next sweep looks at it again
--   sales      every sale single, its time to the minute, until it is past 28 days and shed (the rule reads
--              sales back 28 days; the history reader asks the game for 28 days back). The day sums an earlier
--              build made of sales past 7 days are shed at the same age, so none is left 28 days after the last
--   goings     30 days, whatever form each is in: the window in which a going can count as a sale
--   kinds, forms, names, settled, sellers: merged, nothing shed (an item, once numbered, keeps its number)
--
-- A sweep's cost follows the store's size, and so does a merge's once a few thousand changes wait: they fall in most
-- blocks (MERGE_AT below). A sweep cut short (a UI load) has shed what it reached, and is not noted as the store's: it
-- is due as before. So the merge of a store that sheds is its sweep, and the day's work sweeps only a store no
-- merge has swept for three days; until its sweep a reader passes over a listing past its end.
--
-- A shed moves figures and marks nothing: it touches no item (Saved.Touch), so no kept number is made anew for it. A
-- sale still kept past its window has some weight in a price until it is shed, so a shed moves a few: on the owner
-- world (19,035 items, 2026-12-22) the sweep a day after the last shed 5,217 records and moved 30 prices and 5 deals,
-- three days after 15,556, 81 and 8. The index makes every item's numbers anew within a day, which carries those; a
-- row or a tooltip is made from the facts as they stand. To mark them here would make anew every item a record was
-- shed of.
--
-- What is saved, at world.upkeep: `day` (the last day whose work was done), `stage` (0: no day's work under way; 1:
-- one is. Builds before kept the store's place there, which another build's list of stores does not share), `sweptOn` (by store's name, the day of its last sweep), `swept` (the last day an earlier
-- build swept every store: what a store with no day of its own is taken to have). An earlier build's `item` and
-- `sweep` are left as they lie and read by nothing.
local GM = GuildMarket
local Clock = GM.Clock
local Runs = GM.Runs
local RunsMerge = GM.RunsMerge
local Saved = GM.Saved
local Listings = GM.Listings
local Sellers = GM.Sellers
local Ledger = GM.Ledger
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
local OVERDUE_DAYS = 7
local TRADER_DAYS = 30
local LISTINGS = "listings"    -- the store whose retention is upkeep's own, since it drops traders with it

local state = nil             -- world.upkeep
local merging = nil           -- the store whose merge is under way: an entry of Saved.Stores()
local sweeping = nil          -- the day that merge began on, where it is a sweep: noted once it ends
local gone = {}               -- the traders the listings' sweep under way drops
local unread = 0              -- the time none of them was read since, as the sweep began

-- Whether the trader was read last before `unread`: no scan of it, and no search of one item there that ended whole, since.
local function LongUnread(trader)
  local _, read = Traders.Info(trader)
  return read > 0 and read < unread and not Reads.Holds(trader)
    and not (Traders.Sightings(trader) > 0 and select(2, Traders.Sighting(trader, 1)) >= unread)
end

-- A stretch of the listings has been folded: the traders are told what left the saved tree with it. With the last one
-- those the sweep drops are emptied.
local function ListingsFolded(_, last)
  local shed = Listings.Shed()
  for trader, count in pairs(shed) do
    Traders.AddShed(trader, count)
    Traders.Counted(trader, -count, 0, 0)
    shed[trader] = nil
  end
  if not last then
    return
  end
  for trader in pairs(gone) do
    if LongUnread(trader) then              -- (nor read meanwhile)
      Traders.Drop(trader)
      Sellers.Drop(trader)
      TraderTable.Stale()                  -- (it counts the lines let go: made anew before the next making reads them)
    end
    gone[trader] = nil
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
  Listings.Store().folded = ListingsFolded
  Ledger.Open(world)              -- (every store is open: this part is the last that has to do with one)
end, Ledger.Note, function()
  return true                      -- (the ledger notes what stands written, so it comes with the last write of a step)
end)

-- Whether retention sheds from the store: a merge of it is then its sweep.
local function Sheds(store)
  return store.name == LISTINGS or store.retain ~= nil
end

-- Sets what a store's merge sheds, as of `now` (nil: nothing), by what the store brought (Saved.Store); a sweep of the
-- listings also drops the traders long unread.
local function Retain(store, now, sweep)
  if store.retain then
    store.retain(now)
  end
  if store.name ~= LISTINGS then
    return
  end
  for trader in pairs(gone) do
    gone[trader] = nil
  end
  unread = now and now - TRADER_DAYS * 86400 or 0
  for trader = 1, sweep and Traders.Count() or 0 do
    if LongUnread(trader) then
      gone[trader] = true
    end
  end
  Listings.Retain(now, gone)
end

-- Begins the store's merge, a sweep or not. An empty store has none to begin: its sweep is over at once.
local function Begin(store, now, sweep)
  Retain(store, now, sweep)
  RunsMerge.Begin(store.runs, sweep, Upkeep)
  merging = Runs.Merging(store.runs) and store or nil
  sweeping = merging and sweep and Saved.Days(now) or nil
  if sweep and not merging then
    if store.name == LISTINGS then
      ListingsFolded(nil, true)              -- (the traders it drops go with the last stretch, and there is none)
    end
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

-- The day's work: the first store whose sweep is due begins it, until none is. Returns whether there was anything to do.
local function Daily(now)
  local today = Saved.Days(now)
  if state.stage == 0 and today <= state.day then
    return false
  end
  local stores, count = Saved.Stores()
  for i = 1, count do
    if SweepDue(stores[i], now) then
      state.stage = 1
      Begin(stores[i], now, true)
      return true
    end
  end
  state.stage, state.day = 0, today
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
    Begin(store, now, Sheds(store))
  end
  return store ~= nil
end

-- Pieces of work until none is left or the deadline has come; the tree is written out as it returns.
local function Run(daily, now, deadlineMs, least, may)
  repeat
    if not merging and may and not may() or not (MergePiece(now, deadlineMs, least) or (daily and Daily(now))) then
      Saved.Flush()
      return true
    end
  until not deadlineMs or Clock.Ms() >= deadlineMs
  Saved.Flush()
  return false
end

function Upkeep.Step(now, deadlineMs, may)
  return Run(true, now, deadlineMs, nil, may)
end

function Upkeep.Merges(now, deadlineMs, least, may)
  return Run(false, now, deadlineMs, least, may)
end

function Upkeep.Due(now)
  return merging ~= nil or Fullest() ~= nil or state.stage ~= 0 or Saved.Days(now) > state.day
end

function Upkeep.Overdue(now)
  return state.day > 0 and Saved.Days(now) >= state.day + OVERDUE_DAYS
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
    Retain(merging, nil, false)
  end
  merging, sweeping = nil, nil
end

function Upkeep.Finish(now)
  repeat until Upkeep.Step(now, nil)
end

GM.Upkeep = Upkeep
