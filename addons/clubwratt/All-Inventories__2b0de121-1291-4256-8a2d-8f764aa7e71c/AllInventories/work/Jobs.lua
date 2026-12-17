-- Jobs: the job runner. A job is a name and a sequence of small steps; the runner gives the jobs a share of each
-- frame, one job at a time in the order they were started, and runs the collector in steps while any job runs
-- (eso-addon-memory, rule 13). The frame's tick and the clock come from whoever wires the runner to the game, so
-- it runs offline as it is.
--
--   Jobs.SHARE_MS                 the time the jobs' steps take of a frame
--   Jobs.COLLECT_MS               the time the collector's steps take of a frame while a job runs
--   Jobs.COLLECT_STEP             the size of one collector step, collectgarbage("step", COLLECT_STEP)
--   Jobs.STEPS_MOST, COLLECT_MOST the most turns each of the frame's loops takes, whatever the clock says
--   Jobs.SCREEN_MS                the share of a job a screen on show waits for
--   Jobs.Start(name, steps, onEnd, share) -> true | false (false: a job of that name is under way)
--        share: the milliseconds of a frame the job's steps take while it is first in the queue (SHARE_MS unless
--        given)
--        steps[i](state) -> true when that step is done, anything else to be called again next; `state` is one
--        table for the job, the steps' own scratch. onEnd(name, outcome, state) is called exactly once, with
--        outcome "done", "stopped: <why>" or "error: <message>"
--   Jobs.Stop(name, why)          ends the job now (its onEnd says "stopped: <why>")
--   Jobs.Running(name) -> true | false;  Jobs.Count() -> jobs under way
--   Jobs.Frame(clock)             one frame's work; clock() -> milliseconds now
--   Jobs.AfterFrame(fn)           fn() after every frame's work (the interface's change notice)
local AI = AllInventories

local Jobs = {}

-- 4 ms a frame: "a few milliseconds a frame" (eso-addon-memory rule 13); at 60 frames a second that is a quarter of
-- a 16.7 ms frame.
Jobs.SHARE_MS = 4
-- 12 ms a frame for a job a screen on show waits for: Guild Market's SCREEN_MS, set on the console ("a menu is up
-- then and a longer frame is not felt", guild-market src/work/Work.lua:170-175); at 4 ms a reading the player waits
-- on takes three times as long.
Jobs.SCREEN_MS = 12
-- 1 ms a frame, the low end of rule 13's "one to two milliseconds a frame" of collector steps while a job runs.
Jobs.COLLECT_MS = 1
-- rule 13's `collectgarbage("step", 1000)`.
Jobs.COLLECT_STEP = 1000
-- No loop ends on a clock alone (rulebook 8a): on the console a clock may stand still within a frame. So each of the
-- frame's two loops also ends after a number of turns. 32 steps: eight a millisecond of the 4 ms share, above what
-- the capture's steps reach while the clock advances (each reads 40 slots or 100 saved records), so the share governs
-- and the cap binds only where the clock stands still. 8 collector steps: rule 13's 1 to 2 ms of steps of 1000.
Jobs.STEPS_MOST = 32
Jobs.COLLECT_MOST = 8

local queue = {}       -- jobs in the order started; a job: { name, steps, onEnd, state, at, ended }
local afterFrame = {}

local function Find(name)
  for i = 1, #queue do
    if queue[i].name == name then
      return i
    end
  end
end

local function End(i, outcome)
  local job = table.remove(queue, i)
  job.ended = true
  if job.onEnd then
    local ok, err = pcall(job.onEnd, job.name, outcome, job.state)
    if not ok and AI.Log then
      AI.Log("job %s: its end threw %s", job.name, tostring(err))
    end
  end
end

function Jobs.Start(name, steps, onEnd, share)
  if Find(name) then
    return false
  end
  queue[#queue + 1] = { name = name, steps = steps, onEnd = onEnd, state = {}, at = 1, ended = false,
    share = share or Jobs.SHARE_MS }
  return true
end

function Jobs.Stop(name, why)
  local i = Find(name)
  if i then
    End(i, "stopped: " .. tostring(why))
  end
end

function Jobs.Running(name)
  return Find(name) ~= nil
end

function Jobs.Count()
  return #queue
end

function Jobs.AfterFrame(fn)
  afterFrame[#afterFrame + 1] = fn
end

-- One step of the first job; true when the job is still under way.
local function RunStep(job)
  local ok, done = pcall(job.steps[job.at], job.state)
  if job.ended then
    return
  end
  if not ok then
    End(1, "error: " .. tostring(done))
  elseif done == true then
    job.at = job.at + 1
    if job.at > #job.steps then
      End(1, "done")
    end
  end
end

function Jobs.Frame(clock)
  local began = clock()
  local ran = #queue > 0
  local turns = 0
  while queue[1] and turns < Jobs.STEPS_MOST and clock() - began < queue[1].share do
    RunStep(queue[1])
    turns = turns + 1
  end
  if ran then
    local collecting = clock()
    turns = 0
    repeat
      collectgarbage("step", Jobs.COLLECT_STEP)
      turns = turns + 1
    until turns >= Jobs.COLLECT_MOST or clock() - collecting >= Jobs.COLLECT_MS
  end
  for i = 1, #afterFrame do
    afterFrame[i]()
  end
end

AI.Jobs = Jobs
