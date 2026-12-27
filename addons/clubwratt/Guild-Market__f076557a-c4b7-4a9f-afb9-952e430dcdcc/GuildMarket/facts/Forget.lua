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
--   Forget.Drop()                a forget whose work threw is under way no more; what it emptied stays empty
--   Forget.Running() -> what   the forget under way; nothing where none is
--   Forget.EMPTIED    "facts forgotten": told in the very step that puts an empty store in a full one's place, so
--                     whoever saved what it derived from the facts (engine/IndexRecords) lets it go in that step, and
--                     no save between that step and the forget's end pairs the two
--
-- The player's journal, own listings, Buy List, settings and answers, and the items themselves, are never read
-- or written here.
--
-- How it keeps the tree whole: a store is emptied in one step (RunsMerge.Empty: a new, empty store in its place in one
-- assignment; a merge of it under way ends there), and for the scans the traders' reads are let go in that same step, as
-- upkeep drops a trader (facts/Upkeep). So a forget cut short (a reload, a crash after a write) leaves both or neither:
-- dropped before the listings, the traders' item lists were gone while the listings stood, and the next read of a trader
-- added each listing again. A trader read since the forget began keeps its read. Last, every item is noted as touched,
-- CHUNK items a piece, so the index and every reading hear of it, and the traders' table is made again.
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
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

local CHUNK = 256             -- items touched a piece

local what, now = nil, 0
local stage, item = 0, 0
local stages = nil

-- The stores to empty, in order.
local function ScanStages()
  local list = { { runs = Listings.Store(), dropTraders = true } }
  for _, runs in ipairs(Goings.Stores()) do
    list[#list + 1] = { runs = runs }
  end
  return list
end

local function SalesStages()
  return { { runs = Sales.Store() }, { runs = Sales.SumStore() } }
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

local function Piece()
  if stage <= #stages then
    RunsMerge.Empty(stages[stage].runs)
    if stages[stage].dropTraders then
      DropTraders()
    end
    stage = stage + 1
    Signal.Emit(Forget.EMPTIED)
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
    finished = Piece()
  until finished or not deadlineMs or Clock.Ms() >= deadlineMs
  Saved.Flush()
  return finished
end

function Forget.Drop()
  what, stages = nil, nil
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
