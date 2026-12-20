-- Housekeeping (capture/Upkeep.lua): the background jobs that keep the saved tree in order. Each is a job of rank
-- BACKGROUND under the name below, with no label: it is nothing the player waits on, so the bar stays clear of it:
--
--   "Merging saved data"    steps the stores' merges (facts/Upkeep.Merges) while a store of Saved.Stores() has
--                           Upkeep.MERGE_AT records waiting, or a merge is under way; past the UI load's start
--                           (below) only once a store has Upkeep.MERGE_CAP waiting
--   "Folding items"         steps the queued folds (Items.FoldStep) while any is queued and no read holds them
--   "Tidying saved data"    steps the day's retention (facts/Upkeep.Step), which is due once a day, at a UI load's
--                           start alone
--
-- Nothing starts before "settled" (the first seconds after arrival belong to every add-on at once). From then a
-- look every Housekeeping.LOOK_MS starts what is due and not running, each start under the room gate
-- (Room.For): refused, it waits for a later look.
--
-- A UI load's start is from its load until the first trader opens in it. A merge cuts its texts in a saved
-- block's sizes, which the console's pool gives back hardly at all (eso-addon-memory, Holes): begun near the
-- session's high it stands as 4 to 6 MB more of the pool for the rest of the UI load. So the merges and the day's
-- work are begun at the start, where the pool is lowest, and past it a merge waits for the next UI load until a
-- store has MERGE_CAP waiting. What waits is read as it is written (Runs.Open joins it), so no reader, the deal
-- marks of a page as it lands included, sees anything other than with it merged.
--
-- The two jobs that merge ("Merging saved data", "Tidying saved data") ask the room for what a merge makes
-- (Upkeep.Cost: the largest store's texts, each byte made twice), at most the margin between where the add-on's own
-- work rests and its limit (Room.TIGHT_MB, Room.LIMIT_MB): a begun merge rests at TIGHT as all background work does,
-- and a whole ask was refused on every look while the pool held above the limit less it, a pool the console keeps
-- for the rest of a UI load, the gate's two full collections forced each 10 s meanwhile. They begin only where no trader is open and no
-- scan runs: a trader's screen, its scan and the Buy List's round (steps of the
-- arrival's flow, which ends as the trader closes) all come while one is, and a merge there piles its megabytes
-- on theirs (console.log 76927-76935: +10.4 MB in 0.5 s at a trader, up to the game's warning). Once begun, a merge
-- runs to its end wherever he goes. A merge's job that ends short of its end (cancelled, failed) lets its merge go
-- (Upkeep.Drop), so nothing it made aside is held until a later one. Each writes one "facts:" line as it ends:
-- the pool before it began, at its highest while it ran and as it ended, the room it asked and the merge's cost,
-- how long after arriving it began, and how many records the store it asked for held waiting as it began.
--
-- Where the support log is on and the game gives a pool reading (a console), one more line as the add-on settles and one as the UI goes: the records waiting
-- for a merge in each store that holds some, so a merge's line reads against them and a store that reaches
-- MERGE_CAP shows (facts A04).
--
--   Housekeeping.Forget(what) -> true, or false and why
--                           the settings page's forget (facts/Forget): "scans" or "sales", as a job of rank
--                           FRESH labelled "Forgetting trader scans" or "Forgetting sales"; refused as
--                           Forget.Begin refuses ("a read is open", "forgetting", "not known")
--   Housekeeping.FORGOT     "forget ended" (what): a forget ran to its end
--   Housekeeping.Look()     one look now (what the timer calls); returns how many jobs it started
--   Housekeeping.LOOK_MS    5,000
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Work = GM.Work
local Room = GM.Room
local Events = GM.Events
local Loop = GM.Loop
local Runs = GM.Runs
local Saved = GM.Saved
local Items = GM.Items
local Reads = GM.Reads
local Upkeep = GM.Upkeep
local Forget = GM.Forget
local Log = GM.Log
local Text = GM.Text
local Memory = GM.Memory
local TradingHouse = GM.TradingHouse
local Scan = GM.Scan

local Housekeeping = {}

Housekeeping.LOOK_MS = 5000
Housekeeping.FORGOT = "forget ended"
Signal.Declare(Housekeeping.FORGOT)

local ROOM_MB = 2                    -- a fold's room
local BYTES_MB = 1024 * 1024         -- the pool's megabyte, in bytes
local settled = false
local early = true                   -- the UI load's start: no trader has opened in it
local merging, folding, tidying = nil, nil, nil
-- The merging job's figures for its line (one such job runs at a time): the room it asked, the store that set it,
-- and the pool's readings before it, at its highest and last.
local askedMb, costMb, askedFor, beforeMb, highestMb, lastMb = 0, 0, "no store", nil, nil, nil
local least, when = Upkeep.MERGE_AT, ""   -- what a store holds for the merging job under way to begin its merge
local arrivedMs = nil                 -- the UI load's first arrival, on the frame clock
local beganS, waitedFor = 0, 0        -- the merging job's start, in seconds after arriving, and its store's waiting

local function MergeDue(waiting)
  local stores, count = Saved.Stores()
  for i = 1, count do
    local runs = stores[i].runs
    if Runs.Merging(runs) or Runs.Waiting(runs) >= waiting then
      return true
    end
  end
  return false
end

-- Seconds since the UI load's first arrival; 0 before it.
local function SinceArrived()
  return arrivedMs and (Clock.Ms() - arrivedMs) / 1000 or 0
end

-- How many records the named store holds waiting for a merge; 0 where no store has the name.
local function WaitingIn(name)
  local stores, count = Saved.Stores()
  for i = 1, count do
    if stores[i].name == name then
      return Runs.Waiting(stores[i].runs)
    end
  end
  return 0
end

-- The waiting records' line: each store that holds some, by name, and the most of them.
local function SayWaiting(moment)
  local stores, count = Saved.Stores()
  local said, most = {}, 0
  for i = 1, count do
    local waiting = Runs.Waiting(stores[i].runs)
    if waiting > 0 then
      said[#said + 1] = stores[i].name .. " " .. Text.Count(waiting)
      most = math.max(most, waiting)
    end
  end
  Log.Add("facts A04", "the records waiting for a merge %s, %.0f s after arriving: %s (the most %s; a merge begins " ..
    "at %s until the first trader opens, then at %s); a trader opened in this UI load: %s", moment, SinceArrived(),
    #said > 0 and table.concat(said, ", ") or "none in any store", Text.Count(most), Text.Count(Upkeep.MERGE_AT),
    Text.Count(Upkeep.MERGE_CAP), early and "no" or "yes")
end

-- (The pool is read only for the line: not where the support log is off.)
local function Read()
  if not Log.On() then
    return
  end
  lastMb = Memory.Pool()
  if lastMb and (not highestMb or lastMb > highestMb) then
    highestMb = lastMb
  end
end

local function MergeStep(_, deadlineMs)
  local finished = Upkeep.Merges(Clock.Seconds(), deadlineMs, least)
  Read()
  return finished
end

local function FoldStep(_, deadlineMs)
  return Items.FoldStep(deadlineMs)
end

local function TidyStep(_, deadlineMs)
  local finished = Upkeep.Step(Clock.Seconds(), deadlineMs)
  Read()
  return finished
end

local function Mb(pool)
  return pool and string.format("%.1f", pool) or "no reading"
end

-- A merging job has ended: what it held aside is let go where it ended short, and its one line is written.
local function Merged(job, reason)
  if reason ~= "done" then
    Upkeep.Drop()
  end
  Log.Add("facts A02", "\"%s\" %s: the pool %s MB before, %s at its highest, %s after; asked %.1f MB of the room (its "
    .. "merge %.1f MB: the store %s, its text twice); begun %s, %.0f s after arriving, the store %s holding %s " ..
    "records waiting", job.name, reason, Mb(beforeMb), Mb(highestMb), Mb(lastMb), askedMb, costMb, askedFor, when,
    beganS, askedFor, Text.Count(waitedFor))
end

local function Ended(job, reason)
  if job == merging then
    merging = nil
    Merged(job, reason)
  elseif job == folding then
    folding = nil
  elseif job == tidying then
    tidying = nil
    Merged(job, reason)
  end
end

local function Start(name, step, mb)
  if not Room.For(mb) then
    return nil
  end
  return Work.Add({ name = name, rank = Work.BACKGROUND, step = step, done = Ended })
end

-- A merging job, under the room its merges make: the pool is read as it begins.
local function StartMerge(name, step, daily)
  local bytes, store = Upkeep.Cost(daily, least)
  costMb, askedFor = bytes / BYTES_MB, store or "no store"
  beganS, waitedFor = SinceArrived(), store and WaitingIn(store) or 0
  askedMb = math.min(costMb, Room.LIMIT_MB - Room.TIGHT_MB)
  beforeMb = Log.On() and Memory.Pool() or nil
  highestMb, lastMb = beforeMb, beforeMb
  return Start(name, step, askedMb)
end

-- Where a merge may begin: no trader open, no scan.
local function Quiet()
  return not TradingHouse.Open() and not Scan.Running()
end

function Housekeeping.Look()
  if not settled or not Saved.World() then
    return 0
  end
  local started = 0
  if not folding and Items.Folding() and not Reads.Open() then
    folding = Start("Folding items", FoldStep, ROOM_MB)
    started = started + (folding and 1 or 0)
  end
  if not merging and not tidying and Quiet() then
    least = early and Upkeep.MERGE_AT or Upkeep.MERGE_CAP
    when = early and "at the UI load's start" or "past the UI load's start, a store holding its cap"
    if MergeDue(least) then
      merging = StartMerge("Merging saved data", MergeStep, false)
      started = started + (merging and 1 or 0)
    elseif early and Upkeep.Due(Clock.Seconds()) then
      tidying = StartMerge("Tidying saved data", TidyStep, true)
      started = started + (tidying and 1 or 0)
    end
  end
  return started
end

local FORGET_LABELS = { scans = "Forgetting trader scans", sales = "Forgetting sales" }

local function ForgetStep(_, deadlineMs)
  return Forget.Step(deadlineMs)
end

function Housekeeping.Forget(what)
  local begun, why = Forget.Begin(what, Clock.Seconds())
  if not begun then
    return false, why
  end
  Work.Add({ name = FORGET_LABELS[what], label = FORGET_LABELS[what], rank = Work.FRESH, step = ForgetStep,
    done = function(_, reason)
      if reason == "done" then
        Signal.Emit(Housekeeping.FORGOT, what)
      end
    end })
  return true
end

Signal.On("trader opened", function()
  early = false
end)

Signal.On(Loop.ARRIVED, function(first)
  if first then
    arrivedMs = Clock.Ms()
  end
end)

Signal.On(Loop.GOES, function()
  if settled and Log.On() and Memory.Pool() and Saved.World() then
    SayWaiting("as the UI goes")
  end
end)

Loop.Settled("housekeeping", function()
  settled = true
  Events.Every("housekeeping", Housekeeping.LOOK_MS, Housekeeping.Look)
  if Log.On() and Memory.Pool() and Saved.World() then
    SayWaiting("as the add-on settles")
  end
end)

GM.Housekeeping = Housekeeping
