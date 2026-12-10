-- Work: the scheduler. Everything the add-on does that takes longer than a moment is a job, run in small steps
-- inside a few milliseconds of each frame, so the game never waits on the add-on.
--
--   Work.Add(job)       adds a job and returns it. A job is a table the caller makes:
--                         name      text, for the log
--                         rank      Work.SCREEN (someone is looking at it), Work.FRESH (what an event just
--                                   touched) or Work.BACKGROUND (everything else)
--                         step      step(job, deadlineMs): does pieces of the work, looks at Clock.Ms() as it
--                                   goes, and returns before deadlineMs. It returns true when the job is
--                                   finished; anything else, and it is called again in a later frame. Or, in
--                                   its place:
--                         each      each(job): does one piece that cannot be cut, and returns true when the job is
--                                   finished; the scheduler calls it while the share lasts (below)
--                         weigh     optional, with each: weigh(job) -> the size of the next piece in the job's own
--                                   units (a count of facts), 1 where none is given; the same until the piece runs
--                         done      optional, done(job, reason): called once, as the job ends
--                         label     optional text: a job that has one shows on the bar once it has run
--                                   Work.SHOW_AFTER_MS, so only work the player can watch carries one
--                         progress  optional, 0 to 1: how far the job is. Its step sets it as it goes
--                       The caller may keep what it likes on the job; Work keeps its own figures in job.life,
--                       where job.life.ended is the reason the job ended with, nil until then.
--   Work.Cancel(job)    ends a job that has not ended. From inside the job's own step, the job ends as that
--                       step returns
--   Work.Frame()        called once a frame by the game's adapter
--   Work.Count()        how many jobs have not ended
--   Work.Doing(what)    what the player is doing, as the game's adapter (game/Scenes) tells it: Work.WORLD (moving
--                       in the world), Work.MENU (a menu, the add-on's screen or a trader up) or Work.COMBAT. The
--                       share of a frame follows it (below). Work.WORLD until told
--   Work.Show(activity) puts on the bar something long that is no job (a flow that waits on the game between
--                       its pieces of work): a table the caller makes with a `label`, a `rank` and, where it
--                       knows how far it is, a `progress`; the caller changes label and progress as it goes.
--                       Returns the activity. Shown already, nothing changes
--   Work.Hide(activity) takes it off the bar
--   Work.Tally()       writes the frames since the last tally, by what he did and by job, as one line (below)
--   Work.Phase(shown, colour)   a job or an activity enters a phase that the bar fills in that colour
--                       (Work.GOLD, Work.GREEN): the phase before ends where its progress stands now, and keeps its
--                       colour up to there. shown.phases lists them in order, { colour =, ends = } (ends nil for
--                       the phase under way). The same colour as the phase under way changes nothing. A job or an
--                       activity with no phase is filled in the bar's own colour
--   Work.Nearing(steps, half, from)   a fraction for work whose end is not known, so that the bar moves and
--                       promises nothing: it nears 1 and never reaches it (0.99 at the most), each `half` steps
--                       taking half of what is left. With `from` (a real measure, 0 to 1) it nears 1 from there
--   Work.Shown()        what the bar should show and its fraction: of the activities and the jobs that have a
--                       label, the first in order (highest rank first, an activity ahead of its rank's jobs)
--                       that has been there Work.SHOW_AFTER_MS, so work over in a moment never flickers on the
--                       bar; nil with none. The signal "work shown" (shown, fraction) tells when that, its
--                       label, its fraction or its phase changes, once a frame at most
--
-- THE RULE, the scheduler's: no step takes more of a frame than its share unless one piece alone is longer, and such
-- a piece begins only as the frame's first work, so the frame pays for that piece alone, never a share and the
-- piece. A job of `each` has its next piece weighed before it begins: its weight times what a unit of that job last took
-- (RATE: learned by the job's name from its steps, at once upward and by a quarter downward; with none learned yet,
-- its pieces begin only as a frame's first work until one is); one that would end
-- past the deadline waits, and a job none of whose pieces ran this frame has not run (so the floor below takes it
-- up first in a frame within WAITED_MOST_MS). A step job below rank SCREEN is weighed by its last lateness (LATE,
-- by name): it is handed its deadline that much earlier, and begun only where that is still ahead or as the frame's
-- first work. A SCREEN job, which he is looking at, is always handed its whole deadline.
--
-- A frame: the jobs are taken in order, highest rank first and first added first within a rank, and each gets
-- one step, until the frame's share of time is spent. The share follows what the player is doing (SHARES): a job
-- of rank SCREEN, which a screen on show waits for, has SCREEN_MS whatever he does; the others share what is left
-- of the frame up to the situation's own share: the whole SCREEN_MS at a menu, WORLD_MS while he moves in the world,
-- none in combat. So a step that returns early without finishing gives the time left to the next job in order, and
-- work that waits loses nothing: it runs when he stops. A frame in combat with no SCREEN job runs nothing, not even
-- the collector, and a full collection owed (a frame of 40 to 95 ms) waits for a menu.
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
-- after each frame's steps, and given a frame of its own, with no step, where it owes a full collection. The
-- pacing and the full collection run guarded as "the collector", and each step and `done` under its job's name, so
-- where the game's frame calls Work.Frame directly inside its door (Loop), the memory meter's calls within the
-- frame are the jobs by name and the collector.
--
-- Lines in the log: a job whose whole life, from Add to its end, passed LIFE_LINE_MS writes one "work:" line with
-- its name, how it ended, its seconds, its frames, its own milliseconds and its longest frame. Work.Tally (Loop
-- calls it as the world is left) writes one "work:" line of the frames since the last: for each of what he did
-- (world, menu, combat) its seconds, the ms of work in it, its longest frame (steps, the collector's pacing and a
-- full collection together) and how many frames passed its share by over a millisecond; for each job its longest
-- step and how many of its steps returned over a millisecond past their deadline; and starts the count again. No
-- table or text is made a frame or a step: the counts live in a few tables by name and by what he does.
--
-- An idle frame does nothing but look: it reads no clock and makes no garbage (with an activity on the bar and no
-- job, it reads the clock once). A frame of steps makes no garbage of its own either.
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

Work.WORLD, Work.MENU, Work.COMBAT = "world", "menu", "combat"
-- The share of a frame, ms. A frame at the console's 57 to 60 a second (Error Catcher's frame counts, LOG 51428 to
-- 53241) is 16.7 ms. SCREEN_MS is the share a SCREEN job had before ("a menu is up then and a longer frame is not
-- seen"): at a menu every job has it, since he waits there for figures and the frame is the menu's, so the session's
-- first pricing (8,452 ms of work, LOG 52167) takes about 12 s instead of 40. WORLD_MS: while he moved, the sweep
-- took 4 ms of every frame for 40 s and he felt the game chop (James, 2026-12-09); half of that is an eighth of a
-- frame, and nothing he looks at waits on it.
local SCREEN_MS, WORLD_MS = 12, 2
local SHARES = {
  [Work.MENU] = { screen = SCREEN_MS, rest = SCREEN_MS },
  [Work.WORLD] = { screen = SCREEN_MS, rest = WORLD_MS },
  [Work.COMBAT] = { screen = SCREEN_MS, rest = 0 },
}
local doing = Work.WORLD
local DOWN = 0.25           -- how far a learned rate or lateness comes down at a step that shows it lower
local RATE, LATE = {}, {}   -- by job name: ms a unit of a piece took; ms a step returned past its deadline
local frameRan = false      -- a step or a piece has run in this frame
local LIFE_LINE_MS = 1000
local WAITED_MOST_MS = 500
local FLOOR_SHARE_MS = 2
Work.SHOW_AFTER_MS = 500
local SHOW_AFTER_MS = Work.SHOW_AFTER_MS
local NEARLY = 0.99             -- the most Work.Nearing says: full is for work that is done
Work.GOLD, Work.GREEN = "gold", "green"
local COLLECTOR = "the collector"   -- the collector's pacing and full collection, as the log names them

Signal.Declare("work shown")

-- The jobs that have not ended, a list for each rank in the order they were added; counts[rank] holds how many.
local queues = { {}, {}, {} }
local counts = { 0, 0, 0 }
local total = 0
local frameNumber = 0
local stepping = nil        -- the job whose step runs now
-- The activities on the bar, a list for each rank in the order they were shown; activity.since is when.
local activities = { {}, {}, {} }
local activityCounts = { 0, 0, 0 }
local activityTotal = 0
local shownJob, shownFraction, shownLabel, shownPhases = nil, nil, nil, 0    -- what "work shown" last told
-- The overruns since the last tally, by job name in the order first met: how many lives, the worst and the sum.
-- Since the last tally: by job name in the order first met, its longest step (ms) and how many steps returned over
-- a millisecond past their deadline; by what he did, ms spent in it, ms of work, the longest frame and how many
-- frames passed their share by over a millisecond.
local jobNames, jobWorst, jobOver, jobN = {}, {}, {}, 0
local doingMs, doingWork, doingWorst, doingOver = {}, {}, {}, {}
local doingSince = nil          -- the clock as `doing` began (its first frame's, at a UI load)
local tallyText = {}            -- the tally's parts, reused
local DOINGS = { "world", "menu", "combat" }
for i = 1, #DOINGS do
  doingMs[DOINGS[i]], doingWork[DOINGS[i]], doingWorst[DOINGS[i]], doingOver[DOINGS[i]] = 0, 0, 0, 0
end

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
  if type(job.name) ~= "string" or type(job.step or job.each) ~= "function" then
    error("Work.Add: a job has a name and a step or an each", 2)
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
    frames = 0, ownMs = 0, longestMs = 0, ranMs = 0,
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

function Work.Doing(what)
  if not SHARES[what] then
    error("Work.Doing: \"" .. tostring(what) .. "\" is none of Work.WORLD, Work.MENU, Work.COMBAT", 2)
  end
  local now = Clock.Ms()
  doingMs[doing], doing, doingSince = doingMs[doing] + now - (doingSince or now), what, now
end

function Work.Nearing(steps, half, from)
  from = from or 0
  return math.min(NEARLY, 1 - (1 - from) * 0.5 ^ (steps / half))
end

function Work.Phase(shown, colour)
  local phases = shown.phases
  if not phases then
    phases = {}
    shown.phases = phases
  end
  local under = phases[#phases]
  if under and under.colour == colour then
    return
  end
  if under then
    under.ends = shown.progress or 0
  end
  phases[#phases + 1] = { colour = colour, ends = nil }
end

function Work.Show(activity)
  if type(activity.label) ~= "string" then
    error("Work.Show: an activity has a label", 2)
  end
  local rank = activity.rank
  if rank ~= Work.SCREEN and rank ~= Work.FRESH and rank ~= Work.BACKGROUND then
    error("Work.Show: the rank of \"" .. activity.label .. "\" is none of Work.SCREEN, Work.FRESH, Work.BACKGROUND", 2)
  end
  if not activity.since then
    activity.since = Clock.Ms()
    local count = activityCounts[rank] + 1
    activities[rank][count] = activity
    activityCounts[rank] = count
    activityTotal = activityTotal + 1
  end
  return activity
end

function Work.Hide(activity)
  if not activity.since then
    return
  end
  local rank = activity.rank
  local list, count = activities[rank], activityCounts[rank]
  local at = 1
  while at <= count and list[at] ~= activity do
    at = at + 1
  end
  for i = at, count do
    list[i] = list[i + 1]
  end
  activityCounts[rank] = count - 1
  activityTotal = activityTotal - 1
  activity.since = nil
end

function Work.Shown()
  if total == 0 and activityTotal == 0 then
    return nil, nil
  end
  local since = Clock.Ms() - SHOW_AFTER_MS
  for rank = 1, RANKS do
    local list = activities[rank]
    for at = 1, activityCounts[rank] do
      if list[at].since <= since then
        return list[at], list[at].progress
      end
    end
    local queue = queues[rank]
    for at = 1, counts[rank] do
      local job = queue[at]
      if job.label and job.life.addedMs <= since then
        return job, job.progress
      end
    end
  end
  return nil, nil
end

-- Tells "work shown" where what is shown, its label or its fraction is another than was last told.
local function TellShown()
  local shown, fraction = Work.Shown()
  local label = shown and shown.label
  local phases = shown and shown.phases and #shown.phases or 0
  if shown ~= shownJob or fraction ~= shownFraction or label ~= shownLabel or phases ~= shownPhases then
    shownJob, shownFraction, shownLabel, shownPhases = shown, fraction, label, phases
    Signal.Emit("work shown", shown, fraction)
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

-- Counts a step's time to its job, for its life and for the tally: its longest step, and a step past its deadline.
local function CountStep(job, began, now, deadline)
  local life = job.life
  local spent = now - began
  life.ranMs = now
  life.frames = life.frames + 1
  life.ownMs = life.ownMs + spent
  if spent > life.longestMs then
    life.longestMs = spent
  end
  local name = job.name
  if not jobWorst[name] then
    jobN = jobN + 1
    jobNames[jobN], jobWorst[name], jobOver[name] = name, 0, 0
  end
  if spent > jobWorst[name] then
    jobWorst[name] = spent
  end
  if now - deadline > 1 then
    jobOver[name] = jobOver[name] + 1
  end
end

-- A learned figure moved toward what a step showed: at once upward, by DOWN downward.
local function Learn(was, saw)
  return (not was or saw > was) and saw or was + (saw - was) * DOWN
end

-- The pieces of a job of `each` while they fit before the deadline (the first of the frame whatever its size).
-- Returns whether it finished and the units it did.
local function Pieces(job, deadline, rate)
  local units, now = 0, Clock.Ms()
  while true do
    local cost = job.weigh and job.weigh(job) or 1
    if frameRan and (not rate or now + cost * rate > deadline) then
      return false, units
    end
    local finished = job.each(job)
    frameRan, units = true, units + cost
    now = Clock.Ms()
    if finished == true or job.life.cancelling or now >= deadline then
      return finished == true, units
    end
  end
end

-- Runs one step of the job and ends the job where the step finished, threw or cancelled it. Returns the clock. A
-- step that the rule kept from beginning (nothing of it ran) is no step: the job is passed over in this frame.
local function Step(job, began, deadline, share)
  local life, name = job.life, job.name
  life.steppedIn = frameNumber
  local ran, finished, units
  local handed = deadline
  if job.each then
    stepping = job
    ran, finished, units = Guard.Call(name, Pieces, job, deadline, RATE[name])
    stepping = nil
    if ran and units == 0 and not finished and not life.cancelling then
      return began
    end
  else
    handed = deadline - (life.rank ~= Work.SCREEN and LATE[name] or 0)
    if handed <= began then
      if frameRan then
        return began
      end
      handed = began + 1
    end
    stepping = job
    ran, finished = Guard.Call(name, job.step, job, handed)
    stepping, frameRan = nil, true
  end
  local now = Clock.Ms()
  if not job.each then
    LATE[name] = Learn(LATE[name], now > handed and now - handed or 0)
  end
  if units and units > 0 and now > began then
    RATE[name] = Learn(RATE[name], (now - began) / units)
  end
  CountStep(job, began, now, handed)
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

-- Writes the frames since the last tally as one line, and starts the count again: by what he did, its time, the
-- work done in it, its longest frame and the frames over its share; by job, its longest step and the steps over a
-- millisecond past their deadline. Nothing where no step ran.
function Work.Tally()
  local now = Clock.Ms()
  doingMs[doing], doingSince = doingMs[doing] + now - (doingSince or now), now
  if jobN > 0 then
    for i = 1, #DOINGS do
      local d = DOINGS[i]
      tallyText[i] = string.format("%s %.0f s, %.0f ms of work, longest frame %.0f ms, %.0f over its share", d,
        doingMs[d] / 1000, doingWork[d], doingWorst[d], doingOver[d])
    end
    for k = 1, jobN do
      local name = jobNames[k]
      tallyText[#DOINGS + k] = string.format("\"%s\" %.0f ms, %.0f", name, jobWorst[name], jobOver[name])
    end
    Log.Add("work", "frames (shares: menu %.0f ms, world %.0f, combat 0, a screen's work %.0f): %s; by job, its longest step "
      .. "and its steps past their deadline: %s", SCREEN_MS, WORLD_MS, SCREEN_MS, table.concat(tallyText, "; ", 1, #DOINGS),
      table.concat(tallyText, "; ", #DOINGS + 1, #DOINGS + jobN))
  end
  for k = 1, jobN do
    jobWorst[jobNames[k]], jobOver[jobNames[k]], jobNames[k] = nil, nil, nil
  end
  for k = 1, #tallyText do
    tallyText[k] = nil
  end
  for i = 1, #DOINGS do
    local d = DOINGS[i]
    doingMs[d], doingWork[d], doingWorst[d], doingOver[d] = 0, 0, 0, 0
  end
  jobN = 0
end

function Work.Frame()
  if stepping then
    return
  end
  if total == 0 then
    if shownJob or activityTotal > 0 then
      TellShown()
    end
    return
  end
  local shares, screen = SHARES[doing], counts[Work.SCREEN] > 0
  if shares.rest == 0 and not screen then
    TellShown()
    return
  end
  if doing == Work.MENU then
    local began = Clock.Ms()
    local ran, settled = Guard.Call(COLLECTOR, Collector.Settle)
    if ran and settled then
      local spent = Clock.Ms() - began
      doingWork[doing], doingWorst[doing] = doingWork[doing] + spent, spent > doingWorst[doing] and spent or doingWorst[doing]
      doingOver[doing] = doingOver[doing] + (spent > SCREEN_MS + 1 and 1 or 0)
      return
    end
  end
  frameNumber, frameRan = frameNumber + 1, false
  local now = Clock.Ms()
  local began = now
  doingSince = doingSince or now
  local deadline, rest = now + (screen and shares.screen or shares.rest), now + shares.rest
  local waited = shares.rest > 0 and Waited(now, Next())
  if waited then
    now = Step(waited, now, now + FLOOR_SHARE_MS < rest and now + FLOOR_SHARE_MS or rest, shares.rest)
  end
  while now < deadline do
    local job = Next()
    if not job then
      break
    end
    if job.life.rank == Work.SCREEN then
      now = Step(job, now, deadline, shares.screen)
    elseif now < rest then          -- (every job after it in order is of a lower rank too)
      now = Step(job, now, rest, shares.rest)
    else
      break
    end
  end
  Guard.Call(COLLECTOR, Collector.Pace)
  local spent = Clock.Ms() - began
  doingWork[doing] = doingWork[doing] + spent
  if spent > doingWorst[doing] then
    doingWorst[doing] = spent
  end
  if spent > (screen and shares.screen or shares.rest) + 1 then
    doingOver[doing] = doingOver[doing] + 1
  end
  TellShown()
end

GM.Work = Work
