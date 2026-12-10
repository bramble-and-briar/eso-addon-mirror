-- Housekeeping (capture/Upkeep.lua): the background jobs that keep the saved tree in order. Each is a job of rank
-- BACKGROUND under the name below, with no label: it is nothing the player waits on, so the bar stays clear of it:
--
--   "Merging saved data"    steps the stores' merges (facts/Upkeep.Merges) while a store of Saved.Stores() has
--                           Upkeep.MERGE_AT records waiting, or a merge is under way
--   "Folding items"         steps the queued folds (Items.FoldStep) while any is queued and no read holds them
--   "Tidying saved data"    steps the day's retention (facts/Upkeep.Step), which is due once a day
--
-- Nothing starts before "settled" (the first seconds after arrival belong to every add-on at once). From then a
-- look every Housekeeping.LOOK_MS starts what is due and not running, each start under the room gate
-- (Room.For): refused, it waits for a later look.
--
--   Housekeeping.Forget(what) -> true, or false and why
--                           the settings page's forget (facts/Forget): "scans" or "sales", as a job of rank
--                           FRESH labelled "Forgetting trader scans" or "Forgetting sales"; refused as
--                           Forget.Begin refuses ("a read is open", "forgetting", "not known")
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

local Housekeeping = {}

Housekeeping.LOOK_MS = 5000

local ROOM_MB = 2
local settled = false
local merging, folding, tidying = nil, nil, nil

local function MergeDue()
  local stores, count = Saved.Stores()
  for i = 1, count do
    local runs = stores[i].runs
    if Runs.Merging(runs) or Runs.Waiting(runs) >= Upkeep.MERGE_AT then
      return true
    end
  end
  return false
end

local function MergeStep(_, deadlineMs)
  return Upkeep.Merges(Clock.Seconds(), deadlineMs)
end

local function FoldStep(_, deadlineMs)
  return Items.FoldStep(deadlineMs)
end

local function TidyStep(_, deadlineMs)
  return Upkeep.Step(Clock.Seconds(), deadlineMs)
end

local function Ended(job)
  if job == merging then
    merging = nil
  elseif job == folding then
    folding = nil
  elseif job == tidying then
    tidying = nil
  end
end

local function Start(name, step)
  if not Room.For(ROOM_MB) then
    return nil
  end
  return Work.Add({ name = name, rank = Work.BACKGROUND, step = step, done = Ended })
end

function Housekeeping.Look()
  if not settled or not Saved.World() then
    return 0
  end
  local started = 0
  if not folding and Items.Folding() and not Reads.Open() then
    folding = Start("Folding items", FoldStep)
    started = started + (folding and 1 or 0)
  end
  if not merging and not tidying then
    if MergeDue() then
      merging = Start("Merging saved data", MergeStep)
      started = started + (merging and 1 or 0)
    elseif Upkeep.Due(Clock.Seconds()) then
      tidying = Start("Tidying saved data", TidyStep)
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
  Work.Add({ name = FORGET_LABELS[what], label = FORGET_LABELS[what], rank = Work.FRESH, step = ForgetStep })
  return true
end

Signal.On(Loop.SETTLED, function()
  settled = true
  Events.Every("housekeeping", Housekeeping.LOOK_MS, Housekeeping.Look)
end)

GM.Housekeeping = Housekeeping
