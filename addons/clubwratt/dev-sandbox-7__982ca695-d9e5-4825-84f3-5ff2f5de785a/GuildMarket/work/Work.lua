-- Work: the scheduler. Everything the add-on does that takes longer than a moment is a job, run in small steps
-- inside a few milliseconds of each frame, so the game never waits on the add-on.
--
--   Work.Add(job)       adds a job and returns it. A job is a table the caller makes:
--                         name      text, for the log
--                         rank      Work.SCREEN (someone is looking at it), Work.FRESH (what an event just
--                                   touched) or Work.BACKGROUND (everything else)
--                         step      step(job, deadlineMs): does a piece of the work, looks at Clock.Ms() as it
--                                   goes, and returns before deadlineMs. It returns true when the job is
--                                   finished; anything else, and it is called again in a later frame
--                         done      optional, done(job, reason): called once, as the job ends
--                         label     optional text: a job that has one shows on the bar
--                         progress  optional, 0 to 1: how far the job is. Its step sets it as it goes
--                       The caller may keep what it likes on the job; Work keeps its own figures in job.life,
--                       where job.life.ended is the reason the job ended with, nil until then.
--   Work.Cancel(job)    ends a job that has not ended. From inside the job's own step, the job ends as that
--                       step returns
--   Work.Frame()        called once a frame by the game's adapter
--   Work.Count()        how many jobs have not ended
--   Work.Shown()        the job the bar should show and its fraction: the first job in order that has a
--                       label; nil with none. The signal "work shown" (job, fraction) tells when either
--                       changes, once a frame at most
--
-- A frame: the jobs are taken in order, highest rank first and first added first within a rank, and each gets
-- one step, until the frame's share of time is spent (SHARE_MS; SCREEN_SHARE_MS while a SCREEN job waits, since
-- a menu is up then and a longer frame is not seen). So a step that returns early without finishing gives the
-- time left to the next job in order.
--
-- A job never waits. When it has nothing to do now it ends, and what waits for the game is a flow or a signal's
-- listener, which adds a new job when there is work. So a step has two answers, finished or not, and there is
-- no idle state.
--
-- No rank is starved: before the frame's jobs in order, one job behind the first gets a step with a deadline
-- FLOOR_SHARE_MS on: the one that last ran longest ago, where it has waited over WAITED_MOST_MS. One such step a
-- frame at most, inside the frame's share. So under SCREEN or FRESH work that fills every frame for
-- minutes, BACKGROUND work still moves.
--
-- A job ends exactly once, in End below and nowhere else, and done hears the reason:
--   "done"        its step returned true
--   "cancelled"   Work.Cancel
--   "failed"      its step threw: the throw is in the log, and nothing else of the job runs
-- A step that cancels its own job and then throws ends it as failed; one that cancels it and returns true, as
-- cancelled.
--
-- Beside the steps the garbage collector is paced (Collector): begun as work begins on an idle scheduler, paced
-- after each frame's steps, and given a frame of its own, with no step, where it owes a full collection.
--
-- Lines in the log: a job whose whole life, from Add to its end, passed LIFE_LINE_MS writes one "work:" line with
-- its name, how it ended, its seconds, its frames, its own milliseconds and its longest frame; a step that
-- returned later than its deadline by more than the frame's share writes one line for its job.
--
-- An idle frame does nothing but look: it reads no clock and makes no garbage. A frame of steps makes no
-- garbage of its own either.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Guard = GM.Guard
local Signal = GM.Signal
local Collector = GM.Collector

local Work = {}

Work.SCREEN = 1
Work.FRESH = 2
Work.BACKGROUND = 3
local RANKS = 3

local SHARE_MS = 4
local SCREEN_SHARE_MS = 12
local LIFE_LINE_MS = 1000
local WAITED_MOST_MS = 500
local FLOOR_SHARE_MS = 2

Signal.Declare("work shown")

-- The jobs that have not ended, a list for each rank in the order they were added; counts[rank] holds how many.
local queues = { {}, {}, {} }
local counts = { 0, 0, 0 }
local total = 0
local frameNumber = 0
local stepping = nil        -- the job whose step runs now
local shownJob, shownFraction = nil, nil    -- what "work shown" last told

local function Remove(job)
  local rank = job.life.rank
  local queue, count = queues[rank], counts[rank]
  local at = 1
  while at <= count and queue[at] ~= job do
    at = at + 1
  end
  for i = at, count do
    queue[i] = queue[i + 1]
  end
  counts[rank] = count - 1
  total = total - 1
end

local function SayLife(job, reason)
  local life = job.life
  local lived = Clock.Ms() - life.addedMs
  if lived >= LIFE_LINE_MS then
    Log.Add("work", "\"%s\" %s after %.1f s and %.0f frame(s): its own %.0f ms in all, %.0f ms in its longest frame",
      job.name, reason, lived / 1000, life.frames, life.ownMs, life.longestMs)
  end
end

-- The one place a job ends.
local function End(job, reason)
  local life = job.life
  if life.ended then
    return
  end
  life.ended = reason
  Remove(job)
  SayLife(job, reason)
  if job.done then
    Guard.Call(job.name, job.done, job, reason)
  end
end

function Work.Add(job)
  if type(job.name) ~= "string" or type(job.step) ~= "function" then
    error("Work.Add: a job has a name and a step", 2)
  end
  if job.rank ~= Work.SCREEN and job.rank ~= Work.FRESH and job.rank ~= Work.BACKGROUND then
    error("Work.Add: the rank of \"" .. job.name .. "\" is none of Work.SCREEN, Work.FRESH, Work.BACKGROUND", 2)
  end
  if job.life and not job.life.ended then
    error("Work.Add: \"" .. job.name .. "\" was added already and has not ended", 2)
  end
  if total == 0 then
    Collector.Began()
  end
  job.life = {
    rank = job.rank, addedMs = Clock.Ms(), ended = nil, cancelling = false, steppedIn = 0,
    frames = 0, ownMs = 0, longestMs = 0, overran = false, ranMs = 0,
  }
  job.life.ranMs = job.life.addedMs
  local count = counts[job.rank] + 1
  queues[job.rank][count] = job
  counts[job.rank] = count
  total = total + 1
  return job
end

function Work.Cancel(job)
  if job == stepping then
    job.life.cancelling = true
  elseif job.life then
    End(job, "cancelled")
  end
end

function Work.Count()
  return total
end

function Work.Shown()
  for rank = 1, RANKS do
    local queue = queues[rank]
    for at = 1, counts[rank] do
      if queue[at].label then
        return queue[at], queue[at].progress
      end
    end
  end
  return nil, nil
end

-- Tells "work shown" where the job shown or its fraction is another than was last told.
local function TellShown()
  local job, fraction = Work.Shown()
  if job ~= shownJob or fraction ~= shownFraction then
    shownJob, shownFraction = job, fraction
    Signal.Emit("work shown", job, fraction)
  end
end

-- The first job in order that has had no step in this frame.
local function Next()
  for rank = 1, RANKS do
    local queue = queues[rank]
    for at = 1, counts[rank] do
      if queue[at].life.steppedIn ~= frameNumber then
        return queue[at]
      end
    end
  end
  return nil
end

-- Of the jobs other than `first`, the one that last ran (or was added) longest ago, where that is over
-- WAITED_MOST_MS before `now`; nil with none. Of two that waited the same, the one before in order.
local function Waited(now, first)
  local found, since = nil, now - WAITED_MOST_MS
  for rank = 1, RANKS do
    local queue = queues[rank]
    for at = 1, counts[rank] do
      local job = queue[at]
      if job ~= first and job.life.ranMs < since then
        found, since = job, job.life.ranMs
      end
    end
  end
  return found
end

-- Counts a step's time to its job, and writes the job's one line where the step overran.
local function CountStep(job, began, now, deadline, share)
  local life = job.life
  local spent = now - began
  life.ranMs = now
  life.frames = life.frames + 1
  life.ownMs = life.ownMs + spent
  if spent > life.longestMs then
    life.longestMs = spent
  end
  if now - deadline > share and not life.overran then
    life.overran = true
    Log.Add("work", "\"%s\" overran: a step returned %.0f ms after its deadline (a frame's share is %.0f ms)",
      job.name, now - deadline, share)
  end
end

-- Runs one step of the job and ends the job where the step finished, threw or cancelled it. Returns the clock.
local function Step(job, began, deadline, share)
  local life = job.life
  life.steppedIn = frameNumber
  stepping = job
  local ran, finished = Guard.Call(job.name, job.step, job, deadline)
  stepping = nil
  local now = Clock.Ms()
  CountStep(job, began, now, deadline, share)
  if not ran then
    End(job, "failed")
  elseif life.cancelling then
    End(job, "cancelled")
  elseif finished == true then
    End(job, "done")
  else
    return now
  end
  return Clock.Ms()
end

function Work.Frame()
  if stepping then
    return
  end
  if total == 0 then
    if shownJob then
      TellShown()
    end
    return
  end
  if Collector.Settle() then
    return
  end
  frameNumber = frameNumber + 1
  local now = Clock.Ms()
  local share = counts[Work.SCREEN] > 0 and SCREEN_SHARE_MS or SHARE_MS
  local deadline = now + share
  local waited = Waited(now, Next())
  if waited then
    now = Step(waited, now, now + FLOOR_SHARE_MS, share)
  end
  while now < deadline do
    local job = Next()
    if not job then
      break
    end
    now = Step(job, now, deadline, share)
  end
  Collector.Pace()
  TellShown()
end

GM.Work = Work
