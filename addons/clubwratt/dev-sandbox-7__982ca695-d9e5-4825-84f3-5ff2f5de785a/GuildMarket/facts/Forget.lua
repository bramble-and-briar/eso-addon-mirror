-- Forget: every scan, or every sale, of the world open let go, in steps that leave a whole tree, for the settings
-- page's two buttons.
--
--   Forget.SCANS      "scans": every listing, every going and every trader's reads (its read times, counts,
--                     whole reads' lines, partial reads, sightings and item lists: Traders.Drop) but a read made
--                     since it began. Kept: the
--                     traders' numbers, names and places, the sellers' names and places, the stands, the sales
--   Forget.SALES      "sales": every guild sale and every day's sum. Kept: each guild's coverage of the game's
--                     event ids, so what was forgotten is not read again from the history, and the listings
--   Forget.Begin(what, now) -> true, or false and why
--                     begins a forget. Refused: "a read is open" (Reads.Open: a read's known set stands on the
--                     facts it would let go), "forgetting" (one is under way), "not known" (another `what`). A
--                     forget of the scans lets go the read kept for a stopped scan's take-up (Reads.Let): its known
--                     set stands on the listings it lets go
--
-- No read stands on what a forget lets go: none is open as it begins, the kept one is let go, and none begins while
-- it runs (capture asks Forget.Running before it opens a read: Scan.Start, Search). So the traders it drops are never
-- dropped under a read (the rule of Reads.Holds).
--   Forget.Step(deadlineMs) -> finished
--                     the next pieces until Clock.Ms() reaches the deadline (one piece at the least); the tree is
--                     written out as it returns
--   Forget.Running() -> what   the forget under way; nothing where none is
--   Forget.EMPTIED    "facts forgotten": told in the very step that puts an empty store in a full one's place, so
--                     whoever saved what it derived from the facts (engine/IndexRecords) lets it go in that step, and
--                     no save between that step and the forget's end pairs the two
--
-- The player's journal, own listings, Buy List, settings and answers, and the items themselves, are never read
-- or written here.
--
-- How it keeps the tree whole: a store is let go by a sweep of its own merge (data/Runs) under a retention that
-- sheds every record: until the merge's last step the saved tree holds the store as it was, and that step puts the
-- new, empty base in its place in one assignment; records added after the merge began (a page read meanwhile)
-- stay. A merge of the store already under way (upkeep's) is first stepped to its end. For the scans, the traders'
-- reads are let go in the step that puts the swept listings in place, as upkeep drops a trader (facts/Upkeep), so a
-- forget cut short (a reload, a crash after a write) leaves both as they were: dropped before it, the traders'
-- item lists were gone while the listings stood, and the next read of a trader added each listing again. A trader
-- read since the forget began keeps its read: its listings of that read stay too. As each store's sweep ends its
-- retention is set back to none (the store's
-- `swapped`, upkeep's own being put back), so no later merge sheds more. Last, every item is noted as touched,
-- CHUNK items a piece, so the index and every reading hear of it, and the traders' table is made again.
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Runs = GM.Runs
local RunsMerge = GM.RunsMerge
local Saved = GM.Saved
local Items = GM.Items
local Listings = GM.Listings
local Goings = GM.Goings
local Sales = GM.Sales
local Traders = GM.Traders
local Reads = GM.Reads
local TraderTable = GM.TraderTable

local Forget = {}

Forget.SCANS, Forget.SALES = "scans", "sales"
Forget.EMPTIED = "facts forgotten"
Signal.Declare(Forget.EMPTIED)

local FAR = 2 ^ 40            -- a time past every record's: a retention at it sheds them all
local CHUNK = 256             -- items touched a piece

local what, now = nil, 0
local stage, item = 0, 0
local stages = nil

-- The stores to sweep, in order, each with how its retention is set and unset.
local function ListingsShed(at)
  Listings.Retain(at, nil)
end

local function ScanStages()
  return {
    { store = Listings.Store, retain = ListingsShed, dropTraders = true },
    { store = Goings.Before, retain = Goings.Retain },
    { store = Goings.Store, retain = Goings.Retain },
  }
end

local function SalesStages()
  return {
    { store = Sales.Store, retain = Sales.Retain },
    { store = Sales.SumStore, retain = Sales.Retain },
  }
end

-- Every trader not read since the forget began (`now`, the second it began counting as before it) let go.
local function DropTraders()
  for trader = 1, Traders.Count() do
    if select(2, Traders.Info(trader)) <= now then
      Traders.Drop(trader)
    end
  end
  TraderTable.Stale()                      -- (it counts the lines let go: made anew before the next making reads them)
end

-- One piece of a store's sweep. Returns true once the store is swept.
local function Sweep(S, deadlineMs)
  local R = S.store()
  if S.begun then
    if Runs.Merging(R) then
      RunsMerge.Step(R, deadlineMs)
    end
    return not S.begun or not Runs.Merging(R)
  end
  if Runs.Merging(R) then
    RunsMerge.Step(R, deadlineMs)      -- (upkeep's merge, under its own retention, goes to its end first)
    return false
  end
  local theirs = R.swapped
  R.swapped = function()
    if S.dropTraders then
      DropTraders()
    end
    S.retain(nil)
    R.swapped = theirs
    S.begun = false
    Signal.Emit(Forget.EMPTIED)
  end
  S.retain(FAR)
  S.begun = true
  RunsMerge.Begin(R, true)
  if not Runs.Merging(R) then
    R.swapped(R)                  -- (an empty store: no merge begins, so its swap is now: the traders go with it)
    return true
  end
  return false
end

local function Piece(deadlineMs)
  if stage <= #stages then
    if Sweep(stages[stage], deadlineMs) then
      stage = stage + 1
    end
    return false
  end
  local last = Items.Count()
  local to = item + CHUNK < last and item + CHUNK or last
  for i = item + 1, to do
    Saved.Touch(i)
  end
  item = to
  if item < last then
    return false
  end
  if what == Forget.SCANS then
    TraderTable.Make(now)
  end
  what, stages = nil, nil
  return true
end

function Forget.Begin(asked, at)
  if what then
    return false, "forgetting"
  end
  if asked ~= Forget.SCANS and asked ~= Forget.SALES then
    return false, "not known"
  end
  if Reads.Open() then
    return false, "a read is open"
  end
  local _, kept = Reads.Kept()
  if kept and asked == Forget.SCANS then
    Reads.Let(kept)
  end
  what, now, stage, item = asked, at, 1, 0
  stages = asked == Forget.SCANS and ScanStages() or SalesStages()
  return true
end

function Forget.Step(deadlineMs)
  if not what then
    return true
  end
  local finished
  repeat
    finished = Piece(deadlineMs)
  until finished or not deadlineMs or Clock.Ms() >= deadlineMs
  Saved.Flush()
  return finished
end

function Forget.Running()
  return what
end

-- A world opened: no forget of the last one goes on.
Saved.Part("forget", function()
  return true
end, function()
  what, stages = nil, nil
end)

GM.Forget = Forget
