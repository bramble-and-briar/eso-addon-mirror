-- Housekeeping (capture/Upkeep.lua): the background jobs that keep the saved tree in order. Each is a job of rank
-- BACKGROUND under the name below, with no label: it is nothing the player waits on, so the bar stays clear of it:
--
--   "Merging saved data"    steps the stores' merges (facts/Upkeep.Merges) while a store of Saved.Stores() has
--                           Upkeep.MERGE_AT records waiting, or a merge is under way; past the UI load's start
--                           (below) only once a store has Upkeep.MERGE_CAP waiting
--   "Folding items"         steps the queued folds (Items.FoldStep) while any is queued and no read holds them
--   "Tidying saved data"    steps the day's work (facts/Upkeep.Step: the sweep of a store no merge has swept for
--                           three days), which is due once a day, at a UI load's start alone; a week overdue
--                           (Upkeep.Overdue), whenever no scan runs, a trader open or not: with the work in the
--                           background off, a UI load in which he turns to a trader first has no start
--
-- Nothing starts before "settled" (the first seconds after arrival belong to every add-on at once). From then a
-- look every Housekeeping.LOOK_MS starts what is due and not running, each start under the room gate
-- (Room.For): refused, it waits for a later look.
--
-- A MERGE GOES IN ROUNDS. It makes texts of a saved block's sizes, twice what it folds: some 9 MB for his listings. The
-- pool gives such room back hardly at all, but uses it again for later texts of that size (eso-addon-memory, Holes). The
-- collector's steps go round the whole Lua heap in some 82 frames, so a merge run as fast as its share lets it had made
-- nearly all of its 9 MB before the first of it was free (console.log 137123-137125: +8.9 MB in ten seconds, the game's
-- own warning with it). So once it has made ROUND_BYTES a merge stands still until the collector has gone round once
-- (Collector.Ask), and what it makes next takes the room of what it let go. It holds little beside the store meanwhile
-- (data/RunsMerge: a stretch), so what a merge adds to the pool is about a round's texts. It takes half a minute for 8,000
-- records waiting in his listings, where it took seven seconds; the saved tree is whole at every moment of it. The job
-- stays: it is the one whose step may do nothing, in frames the collector works in.
--
-- A UI load's start is from its load until the first trader opens in it. The merges and the day's
-- work are begun at the start, where the pool is lowest, and past it a merge waits for the next UI load until a
-- store has MERGE_CAP waiting. What waits is read as it is written (Runs.Open joins it), so no reader, the deal
-- marks of a page as it lands included, sees anything other than with it merged.
--
-- The two jobs that merge ("Merging saved data", "Tidying saved data") ask the room for what a merge makes
-- (Upkeep.Cost: the largest store's), at most MERGE_MB, what a merge in rounds adds to the pool. They begin only where
-- no trader is open and no scan runs: a trader's screen, its scan and the Buy List's round (steps of the arrival's
-- flow, which ends as the trader closes) all come while one is, and a merge there piles its megabytes on theirs (console.log 76927-76935: +10.4 MB in 0.5 s at a trader, up to the game's warning). Once begun, a merge
-- runs to its end wherever he goes. A merge's job that ends short of its end (cancelled, failed) lets its merge go
-- (Upkeep.Drop), so nothing it made aside is held until a later one.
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
local Guard = GM.Guard
local Work = GM.Work
local Room = GM.Room
local Collector = GM.Collector
local Events = GM.Events
local Loop = GM.Loop
local Runs = GM.Runs
local RunsMerge = GM.RunsMerge
local Saved = GM.Saved
local Items = GM.Items
local Reads = GM.Reads
local Upkeep = GM.Upkeep
local Forget = GM.Forget
local TradingHouse = GM.TradingHouse
local Scan = GM.Scan

local Housekeeping = {}

Housekeeping.LOOK_MS = 5000
Housekeeping.FORGOT = "forget ended"
Signal.Declare(Housekeeping.FORGOT)

local ROOM_MB = 2                    -- a fold's room
-- What a merge makes before it waits for the collector, and the room it asks at the most. By the model of the console's
-- pool (reports/merge: his listings, 8,000 waiting) the pool rises 0.8 MB at 256 KB a round, 1.2 at 512, 1.5 at 768 and 4.2
-- with no rounds, in 58, 33, 24 and 8 seconds; before a merge went by stretches it rose 7.0.
local ROUND_BYTES = 512 * 1024
local MERGE_MB = 2
local BYTES_MB = 1024 * 1024         -- the pool's megabyte, in bytes
local settled = false
local early = true                   -- the UI load's start: no trader has opened in it
local merging, folding, tidying = nil, nil, nil
local least = Upkeep.MERGE_AT         -- what a store holds for the merging job under way to begin its merge
local madeAt = 0                      -- what merges had made as its round began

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

-- A step of a merging job: none while the collector goes round; a round's worth made, it is asked to.
local function Rounded(step, deadlineMs)
  if Collector.Asked() then
    return false
  end
  local finished = step(deadlineMs)
  if not finished and RunsMerge.Made() - madeAt >= ROUND_BYTES then
    madeAt = RunsMerge.Made()
    Collector.Ask()
  end
  return finished
end

-- Where a merge may begin: no trader open, no scan.
local function Quiet()
  return not TradingHouse.Open() and not Scan.Running()
end

-- Where the day's work may begin: there, or a week overdue at a trader too.
local function MayTidy()
  return Quiet() or Upkeep.Overdue(Clock.Seconds()) and not Scan.Running()
end

local function Merges(deadlineMs)
  return Upkeep.Merges(Clock.Seconds(), deadlineMs, least, Quiet)
end

local function Tidies(deadlineMs)
  return Upkeep.Step(Clock.Seconds(), deadlineMs, MayTidy)
end

local function MergeStep(_, deadlineMs)
  return Rounded(Merges, deadlineMs)
end

local function FoldStep(_, deadlineMs)
  return Items.FoldStep(deadlineMs)
end

local function TidyStep(_, deadlineMs)
  return Rounded(Tidies, deadlineMs)
end

-- A merging job has ended: what it held aside is let go where it ended short.
local function Merged(reason)
  if reason ~= "done" then
    Upkeep.Drop()
  end
end

local function Ended(job, reason)
  if job == merging then
    merging = nil
    Merged(reason)
  elseif job == folding then
    folding = nil
  elseif job == tidying then
    tidying = nil
    Merged(reason)
  end
end

local function Start(name, step, mb)
  if not Room.For(mb) then
    return nil
  end
  return Work.Add({ name = name, rank = Work.BACKGROUND, step = step, done = Ended })
end

-- A merging job, under the room its merges make.
local function StartMerge(name, step, daily)
  local bytes = Upkeep.Cost(daily and Clock.Seconds() or nil, least)
  madeAt = RunsMerge.Made()
  return Start(name, step, math.min(bytes / BYTES_MB, MERGE_MB))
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
  if not merging and not tidying and MayTidy() then
    local overdue = not early and Upkeep.Overdue(Clock.Seconds())
    least = early and Upkeep.MERGE_AT or Upkeep.MERGE_CAP
    if MergeDue(least) and Quiet() then
      merging = StartMerge("Merging saved data", MergeStep, false)
      started = started + (merging and 1 or 0)
    elseif (early or overdue) and Upkeep.Due(Clock.Seconds()) then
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

local function ForgetWhole()
  repeat until Forget.Step(nil)       -- (a step is one piece at the least, and with no deadline one alone)
end

function Housekeeping.Forget(what)
  local begun, why = Forget.Begin(what, Clock.Seconds())
  if not begun then
    return false, why
  end
  if Work.Rests(Work.FRESH) then
    -- (the settings menu with the work in the background off, or no room: no job would get a step, and a forget not begun
    -- is lost as the UI goes. He asked for it here, so it is done here, in one piece)
    if Guard.Call("a forget", ForgetWhole) then
      Signal.Emit(Housekeeping.FORGOT, what)
    else
      Forget.Drop()
    end
    return true
  end
  Work.Add({ name = FORGET_LABELS[what], label = FORGET_LABELS[what], rank = Work.FRESH, step = ForgetStep,
    done = function(_, reason)
      if reason == "done" then
        Signal.Emit(Housekeeping.FORGOT, what)
      else
        Forget.Drop()                 -- (a step threw: no scan would begin while it is under way; he may ask it again)
      end
    end })
  return true
end

Signal.On("trader opened", function()
  early = false
end)

Loop.Settled("housekeeping", function()
  settled = true
  Events.Every("housekeeping", Housekeeping.LOOK_MS, Housekeeping.Look)
end)

GM.Housekeeping = Housekeeping
