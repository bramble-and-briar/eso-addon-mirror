-- Strings: what the console's pool gives back of strings the size of a store's block, measured once by itself.
-- The stores rewrite blocks of about 1,700 bytes (data/Runs, data/TextBlocks) and records of a few hundred as they
-- merge; how much of the pool such strings leave behind once freed is not known (the field figures know small
-- tables, flat arrays and one 8 MB string). This measures it on the console.
--
-- The question its lines answer: of strings of 1,700 and of 425 bytes made and let go, how much of the pool comes
-- back after the collections the console needs? (design-notes section 5, row F1.)
--
--   mem: strings of 1,700 bytes: 4.00 MB of them (2,467 strings) made in 3 steps and let go, a measurement made by
--        itself, first of the two sizes (run 1 of 3 for version 0.1.0, begun with room: the pool at 41.20 MB): the
--        pool 41.20 -> 45.90 MB at the peak (+4.70) -> 42.10 MB after two full collections, so 3.80 of the
--        4.70 MB came back; the heap 120.1 -> 124.3 -> 120.2 MB
--
-- When: AFTER_MS after the first arrival of a UI load (after "settled" and the census), on the first RUNS UI
-- loads of each version of the add-on, and never after; the count is kept in the saved tree's settings
-- (`diagStringsBuild`, the version counted for, and `diagStringsRuns`). A UI load whose pool has no room for
-- twice what it makes (Room.For) makes nothing, says so and is not counted. The count rises as the job begins,
-- so a UI load that ends inside it is counted too. Each run makes both sizes, in turns: odd runs 1,700 bytes
-- first, even runs 425 first, since the room the first size frees may be reused by the second.
--
-- The job is a BACKGROUND job. For each size: the collector's full pair (Collector.Full) and the pool and the
-- heap read; strings made until MB_EACH megabytes of text are held, in steps to the deadline; the readings at the
-- peak; every string let go, the full pair again, and the readings after. No setting and no command starts it.
-- Where the game gives no pool reading as this file runs, nothing is measured.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Work = GM.Work
local Room = GM.Room
local Collector = GM.Collector
local Events = GM.Events
local Loop = GM.Loop
local Memory = GM.Memory
local Saved = GM.Saved

local Strings = {}

local SIZES = { 1700, 425 }
local MB_EACH = 4
local RUNS = 3
local AFTER_MS = 40000
local MB = 1048576
local TAIL = 10             -- the digits that make each string its own

local format = string.format
local floor = math.floor

local function Read(job, at)
  job[at .. "Pool"], job[at .. "Heap"] = Memory.Pool(), Memory.Heap()
end

local function Say(job, size)
  local before, peak, after = job.beforePool, job.peakPool, job.afterPool
  local took = peak - before
  Log.Add("mem", "strings of %s bytes: %.2f MB of them (%s strings) made in %s steps and let go, a measurement made " ..
    "by itself, %s of the two sizes (run %s of %s for version %s, begun with room: the pool at %.2f MB): the pool " ..
    "%.2f -> %.2f MB at the peak (%+.2f) -> %.2f MB after two full collections, so %.2f of the %.2f MB came back; " ..
    "the heap %.1f -> %.1f -> %.1f MB", Text.Count(size), job.made * size / MB, Text.Count(job.made),
    Text.Count(job.steps), job.index == 1 and "first" or "second", Text.Count(job.run), Text.Count(RUNS),
    tostring(GM.version), job.startPool, before, peak, took, after, peak - after, took, job.beforeHeap or 0,
    job.peakHeap or 0, job.afterHeap or 0)
end

local function LetGo(job)
  local held = job.held
  for i = 1, job.made do
    held[i] = nil
  end
end

-- The size the job is at: odd runs take SIZES in order, even runs the other way.
local function SizeAt(job)
  local index = job.run % 2 == 1 and job.index or #SIZES + 1 - job.index
  return SIZES[index]
end

local function Make(job, deadline)
  local size = SizeAt(job)
  local held, base, count = job.held, job.base, job.count
  local made = job.made
  while made < count do
    made = made + 1
    held[made] = base .. format("%010.0f", made)
    if Clock.Ms() >= deadline then
      break
    end
  end
  job.made = made
  if made >= count then
    Read(job, "peak")
    job.phase = "release"
  end
  return size
end

local function Step(job, deadline)
  job.steps = job.steps + 1
  if job.phase == "before" then
    local size = SizeAt(job)
    Collector.Full()
    Read(job, "before")
    job.held, job.made, job.steps = {}, 0, 0
    job.count = floor(MB_EACH * MB / size)
    job.base = string.rep("#", size - TAIL)
    job.phase = "make"
  elseif job.phase == "make" then
    Make(job, deadline)
  else
    LetGo(job)
    job.held, job.base = nil, nil
    Collector.Full()
    Read(job, "after")
    Say(job, SizeAt(job))
    job.index, job.phase = job.index + 1, "before"
    return job.index > #SIZES
  end
  return false
end

local function Done(job, reason)
  if job.held then
    LetGo(job)
    job.held = nil
    Log.Add("mem", "the strings' measurement ended %s before its end: what it held is let go", tostring(reason))
  end
end

local function Begin()
  local root = Saved.Root()
  local settings = root and root.settings
  if type(settings) ~= "table" then
    return
  end
  if settings.diagStringsBuild ~= GM.version then
    settings.diagStringsBuild, settings.diagStringsRuns = GM.version, 0
  end
  local runs = tonumber(settings.diagStringsRuns) or 0
  if runs >= RUNS then
    return
  end
  local pool = Memory.Pool()
  if not pool or not Room.For(2 * MB_EACH) then
    Log.Add("mem", "the strings' measurement (run %s of %s) waits for a UI load with room: the pool at %s MB, " ..
      "and it would take about %.0f MB", Text.Count(runs + 1), Text.Count(RUNS),
      pool and Text.Format("%.2f", pool) or "not read", 2 * MB_EACH)
    return
  end
  settings.diagStringsRuns = runs + 1
  Work.Add({ name = "strings of a block's size", rank = Work.BACKGROUND, step = Step, done = Done, run = runs + 1,
    index = 1, phase = "before", steps = 0, made = 0, startPool = pool })
end

local function Arrived(first)
  if first then
    Events.Later("strings", AFTER_MS, Begin)
  end
end

if Memory.Pool() then
  Signal.On(Loop.ARRIVED, Arrived)
end

GM.Strings = Strings
