-- Work: the scheduler. Everything the add-on does that takes longer than a moment is a job, run in small steps
-- inside a few milliseconds of each frame, so the game never waits on the add-on.
--
--   Work.Add(job)       adds a job and returns it. A job is a table the caller makes:
--                         name      text, for the log
--                         rank      Work.SCREEN (someone is looking at it), Work.FRESH (what an event just
--                                   touched) or Work.BACKGROUND (everything else)
--                         step      step(job, deadlineMs): does pieces of the work and looks at Clock.Ms() after
--                                   every piece (an item walked, a row made, a record read), returning once
--                                   it has reached deadlineMs (THE RULE, below). It returns true when the job
--                                   is finished; anything else, and it is called again in a later frame. Or,
--                                   in its place:
--                         each      each(job, deadlineMs): does one piece, and returns true when the job is
--                                   finished; the scheduler calls it while the share lasts (below). A piece that
--                                   can be left half way returns at the deadline and goes on at the next call
--                         weigh     optional, with each: weigh(job) -> the size of the next piece in the job's own
--                                   units (a count of facts), 1 where none is given; the same until the piece runs
--                         done      optional, done(job, reason): called once, as the job ends
--                         label     optional text: a job that has one shows on the bar once it has run
--                                   Work.SHOW_AFTER_MS, so only work the player can watch carries one
--                         progress  optional, 0 to 1: how far the job is. Its step sets it as it goes
--                         midway    optional, set by its step as it returns: true where it left a piece half way that
--                                   another job's work would undo (an item's making: engine/Figures). While the
--                                   frame's first job is midway no other gets the floor's step (below)
--                       The caller may keep what it likes on the job; Work keeps its own figures in job.life,
--                       where job.life.ended is the reason the job ended with, nil until then.
--   Work.Cancel(job)    ends a job that has not ended. From inside the job's own step, the job ends as that
--                       step returns
--   Work.Frame(usedMs)  called once a frame by the game's adapter, with the add-on time every add-on (this one's own
--                       handlers included) has used in this frame so far, as the game counts it; nil as none
--                       (OTHERS, below)
--   Work.Count()        how many jobs have not ended
--   Work.Doing(what)    what the player is doing, as the game's adapter (game/Scenes) tells it: Work.WORLD (moving
--                       in the world), Work.TRADING (a trader's screen or a screen of the add-on's is up),
--                       Work.MENU (any other menu of the game's), Work.COMBAT or Work.MAP (the game's world map
--                       on show). The share of a frame follows it (below). Work.WORLD until told
--   Work.DOING          "work doing" (what): told as that changes
--   Work.Fits(ms)       whether a piece its job takes to last that many ms fits where he is: anywhere but a
--                       light place, any piece; there, one within the place's share (LIGHT). A job that can set a
--                       piece aside asks before it offers the piece, by a rate of its own for such pieces: the
--                       scheduler's rate of a job is of every piece it has, the cheapest included
--   Work.SCREEN_MS      the share of a frame a SCREEN job has: what one step may hold, ms
--   Work.Show(activity) puts on the bar something long that is no job (a flow that waits on the game between
--                       its pieces of work): a table the caller makes with a `label`, a `rank` and, where it
--                       knows how far it is, a `progress`; the caller changes label and progress as it goes.
--                       With `holds` true (a scan's activity: capture/ScanBar), once it shows it holds the bar
--                       until it is hidden (Work.Shown, below). Returns the activity. Shown already, nothing changes
--   Work.Hide(activity) takes it off the bar
--   Work.Tally()        writes the frames since the last tally, by what he did and by job, as one line (below); the
--                       world is left then, so the next frame's length is a loading screen's and is not counted
--   Work.GOLD, Work.GREEN, Work.PURPLE   the colours a scan's picture names (ui/Bar's Bar.COLOURS)
--   Work.Shown()        what the bar should show and its fraction: an activity that holds the bar (`holds`) and
--                       has been there Work.SHOW_AFTER_MS, whatever rank it is and whatever rests, so nothing
--                       takes the bar's words, its fill or the widget's ring from it until it is hidden (James,
--                       2026-12-16: "the bar kind of flickers sometimes, and the text kind of flickers": a SCREEN
--                       job with a label, the Market's reading as each page of a scan lands, took the bar from
--                       the scan's FRESH activity and gave it back). Else, of the activities and the jobs that
--                       have a label, the first in order (highest rank first, an activity ahead of its rank's
--                       jobs) that has been there Work.SHOW_AFTER_MS, so work over in a moment never flickers on
--                       the bar; nil with none. Where none of the work that runs shows and work rests (below),
--                       it is the rest that shows, a label and no fraction: Work.PAUSED for want of room, else
--                       Work.WAITING, in the words of what it waits for (combat's end, the map's closing: the
--                       situation's `waits`, SHARES). Away, nothing shows. The
--                       signal "work shown" (shown, fraction) tells when that, its label or its fraction
--                       changes, or Work.Behind's fraction does, once a frame at most
--   Work.Behind() -> job, fraction   while an activity holds the bar: the first other job or activity Work.Shown
--                       would name without it that gives a fraction (a number), and that fraction; nothing
--                       otherwise. The bar draws it behind, with no words
--   Work.Rests(rank)    whether work of that rank rests now. What waits on the game between its pieces of work
--                       (a flow that asks a server by itself) asks this before each ask, and waits where it does
--   Work.Away(on)       he is away from the add-on (AWAY, below), as the game's adapter tells it; not away until told
--   Work.AWAY           "work away" (on): told as that changes
--
-- REST. The room (Room.Look, about once a second) says how much memory is left, and work rests by it, a job
-- where it stands and with all it holds: at Room.TIGHT the BACKGROUND jobs (what the add-on does by itself) get
-- no step; at Room.FULL only a SCREEN job does. Nothing is cancelled: as the room opens the jobs go on. A rank that
-- rests is not there for the frame: not in its order, not for the floor below, not on the bar.
-- In combat and while the world map shows, too, only a SCREEN job runs (the share above), and the bar says that the
-- rest waits for its end (James: "It should probably just say that somewhere in the UI that it's waiting for that").
--
-- AWAY. Where the add-on is set to work only while he is at it (game/Parts, background off), the game's adapter
-- says when he is away from it: neither a trader's screen nor a screen of the add-on's is up. Away, a frame does
-- nothing: no job of any rank gets a step, the floor included, the room is not looked at, no frame is measured, the
-- collector is not paced, nothing shows, and every rank rests (Work.Rests). Nothing is cancelled: a job rests where
-- it stands with all it holds and goes on in the first frame he is back.
--
-- LIGHT. Only at a trader's screen or a screen of the add-on's does the work have the frame (James, 2026-12-17: "when
-- we're actually at a trader or looking at the market screen, I think it's fine for things to kind of chop up ... any
-- background work at menus should be dropped ... being smooth is better"). Everywhere else he plays or reads a menu
-- of the game's, and a place is light (SHARES `light`: the world, another menu): the work has the world's small
-- share there, and a job that can tell a piece too long for it sets the piece aside for the next trader or screen
-- and goes on with the rest (Work.Fits: by the job's own rate of such pieces; engine/Index's two jobs). The
-- field's frames over
-- the world's 2 ms were such pieces, one a frame as its first work (THE RULE), an item's making of up to 37 ms,
-- three a second while prices were derived (console.log 105355). A job whose every piece is long adds itself only
-- where the work has the frame (features/wiring/SaleMeasure).
--
-- THE RULE, every job's: no step holds a frame past the share of the state it runs in. The scheduler hands each step
-- its deadline, the end of the share left in this frame, and a step looks at the clock after every piece of its
-- work and returns once the clock has reached it: so a step ends within one piece of its deadline, and the size of
-- a step follows the clock, never a count of pieces between two looks. A piece is the least the work can be cut
-- to (one item walked, one row made, one saved block read); a piece that may be long by itself (an item's making,
-- whose time follows its sales and listings) is a job of `each`, so that it is weighed before it begins: its weight
-- times what a unit of that job last took (RATE: learned by the job's name from its steps, at once upward and by a
-- quarter downward; with none learned yet, its pieces begin only as a frame's first work until one is). One that
-- would end past the deadline waits, and a job none of whose pieces ran this frame has not run (so the floor below
-- takes it up first in a frame within WAITED_MOST_MS). Such a piece longer than a whole share begins only as the
-- frame's first work, so the frame pays for that piece alone, never a share and the piece: the one way a frame
-- holds work past its share, and the job's line in the log says by how much (below).
--
-- A frame: the jobs are taken in order, highest rank first and first added first within a rank, and each gets
-- one step, until the frame's share of time is spent. The share follows what the player is doing (SHARES): a job
-- of rank SCREEN, which a screen on show waits for, has SCREEN_MS whatever he does; the others share what is left
-- of the frame up to the situation's own share: the whole SCREEN_MS at a trader's screen or the add-on's, WORLD_MS
-- while he moves in the world or reads another menu, none in combat or on the map. So a step that returns early
-- without finishing gives the time left to the next job
-- in order, and work that waits loses nothing: it runs when he stops. A frame in combat or on the map with no SCREEN
-- job runs nothing, not even the collector, and a full collection owed (a frame of 40 to 95 ms) waits for a trader's
-- screen or the add-on's.
--
-- OTHERS. The share is of the frame's add-on time, every add-on's: the time already used in the frame when
-- Work.Frame is called (the game's own count, handed in by its adapter) comes off the share first, so a frame in
-- which other add-ons did heavy work gets less of the add-on's, or none. No number is added for it: what is left is
-- the share less what was used. Nothing starves: where the share is used up, the floor below still gives the job
-- that waited longest one step of FLOOR_SHARE_MS every WAITED_MOST_MS. The tally's line says how many frames with
-- work took less for it, how many stood aside, and the most add-on time a frame had used before the work. The rule knows no job of this add-on's: Work and the
-- figure handed to Work.Frame are all it needs.
--
-- A job never waits. When it has nothing to do now it ends, and what waits for the game is a flow or a signal's
-- listener, which adds a new job when there is work. So a step has two answers, finished or not, and there is
-- no idle state.
--
-- No rank is starved: before the frame's jobs in order, one job behind the first gets a step with a deadline
-- FLOOR_SHARE_MS on: the one that last ran longest ago, where it has waited over WAITED_MOST_MS. One such step a
-- frame at most, inside the frame's share. So under SCREEN or FRESH work that fills every frame for
-- minutes, BACKGROUND work still moves. The one wait it makes: while the first job is midway through a piece that
-- another job's step would undo, the floor waits for that piece's end (the longest, an item of thousands of facts, some
-- twenty frames); in a frame other add-ons used up, the first job itself gets the floor's step then.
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
-- Lines in the log: a job whose whole life, from Add to its end, passed LIFE_LINE_MS, or one of whose steps returned
-- HITCH_MS or more past its deadline (a stutter the eye sees; a step a few ms late is counted in the frames' line
-- alone: it wrote a third of the log's lines, console.log 82948-85102), writes one "work:" line as it ends with its name, how it ended, its seconds,
-- its frames, its own milliseconds, its longest frame and, where a step returned past its deadline, the most it did. Work.Tally (Loop
-- calls it as the world is left) writes one "work:" line of the frames since the last: for each of what he did
-- (world, menu, trading, combat, map) its seconds, the ms of work in it, its longest frame (steps, the collector's
-- pacing and a
-- full collection together) and how many frames passed its share by over a millisecond; for each job its longest
-- step and how many of its steps returned over a millisecond past their deadline; and starts the count again. The
-- same line is written as he opens a menu from the world or from combat (an export is made from a menu: the
-- logger's own settings page) where the last, or the scheduler's first word of what he does, was
-- SAY_EVERY_MS ago or more, so an export made with
-- no loading screen before it carries the frames up to that menu. Nothing is written where no step ran and no
-- frame was slow. No table or text is made a frame or a step: the counts live in a few tables by name and by what
-- he does.
--
-- THE FRAMES' LENGTHS, which tell a slow frame of the add-on's from one of the game's, are measured only while the
-- support log is on (Log.On()): each frame reads the clock once as Work.Frame begins, and the time since the frame
-- before is that frame's whole length, the game's drawing and every add-on included. A frame of SLOW_MS or more is
-- slow, one of HITCH_MS or more a hitch; each is counted as carrying the add-on's work (a step, the collector's
-- pacing or a full collection ran in it, with the ms they took) or carrying none. They are counted by what he did
-- (world, menu, trading, combat, map), and again in two windows: the LEFT_MS after a menu of any kind is left for
-- the world (a trader's screen
-- hiding is one), and the ASKED_MS after a screen asked for its figures (a SCREEN job added: a change of tab or
-- place on the add-on's screen, a trader's page judged). The first SETTLE_MS of frames after a UI load or a
-- loading screen are the arrival's, every add-on's at once, and are not counted. Per frame that is one clock read,
-- a few comparisons and at most three windows' counts, no garbage; with the log off, one call of Log.On().
--
-- An idle frame does nothing but look: it reads no clock (but the one above, with the support log on) and makes no
-- garbage (with an activity on the bar and no job, it reads the clock once). A frame of steps makes no garbage of
-- its own either.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Guard = GM.Guard
local Signal = GM.Signal
local Collector = GM.Collector
local Room = GM.Room

local Work = {}

Work.SCREEN = 1
Work.FRESH = 2
Work.BACKGROUND = 3
local RANKS = 3

Work.WORLD, Work.MENU, Work.TRADING, Work.COMBAT, Work.MAP = "world", "menu", "trading", "combat", "map"
-- The share of a frame, ms. A frame at the console's 57 to 60 a second (Error Catcher's frame counts, LOG 51428 to
-- 53241) is 16.7 ms. SCREEN_MS is the share a SCREEN job had before ("a menu is up then and a longer frame is not
-- seen"): at a trader's screen or the add-on's every job has it, since he waits there for figures and scans there for
-- minutes on end, so the session's first pricing (8,452 ms of work, LOG 52167) takes about 12 s instead of 40; beside
-- the game's own work it makes frames of about 21 ms, 47 a second, which every other menu had too until 1.0.50 (448
-- of 795 menu frames slow, console.log 105382), so those are light now (LIGHT). WORLD_MS: while he moved, the sweep
-- took 4 ms of every frame for 40 s and he felt the game chop (James, 2026-12-09); half of that is an eighth of a
-- frame, and nothing he looks at waits on it. The map waits as combat does (James, 2026-12-16: "right after a scan,
-- sometimes I'll open the map, and I'll be scrolling somewhere, and it's really choppy. While the full map is up, I
-- think we should halt the background stuff temporarily"); `waits`, where none is handed: the words of the wait.
local SCREEN_MS, WORLD_MS = 12, 2
Work.SCREEN_MS = SCREEN_MS
local SHARES = {
  [Work.TRADING] = { screen = SCREEN_MS, rest = SCREEN_MS },
  [Work.MENU] = { screen = SCREEN_MS, rest = WORLD_MS, light = true },
  [Work.WORLD] = { screen = SCREEN_MS, rest = WORLD_MS, light = true },
  [Work.COMBAT] = { screen = SCREEN_MS, rest = 0, waits = "Paused until combat ends" },
  [Work.MAP] = { screen = SCREEN_MS, rest = 0, waits = "Paused while the map is open" },
}
local doing = Work.WORLD
local DOWN = 0.25           -- how far a learned rate comes down at a step that shows it lower
local RATE = {}             -- by job name: ms a unit of a piece took
local frameRan = false      -- a step or a piece has run in this frame
local LIFE_LINE_MS = 1000
local WAITED_MOST_MS = 500
local FLOOR_SHARE_MS = 2
Work.SHOW_AFTER_MS = 500
local SHOW_AFTER_MS = Work.SHOW_AFTER_MS
Work.GOLD, Work.GREEN, Work.PURPLE = "gold", "green", "purple"
local COLLECTOR = "the collector"   -- the collector's pacing and full collection, as the log names them
local LOOK_FRAMES = 60          -- the room is looked at once in this many frames: about a second
-- What the bar shows while work rests and none that runs shows. A UI reload gives the pool back (console.log
-- 60970: 81 MB to 37.4 across one).
Work.PAUSED = { label = "Paused: add-on memory is nearly full. Reload the UI to free it." }
Work.WAITING = { label = SHARES[Work.COMBAT].waits }   -- (its label the situation's, as Work.Doing is told it)

Signal.Declare("work shown")
Work.AWAY, Work.DOING = "work away", "work doing"
Signal.Declare(Work.AWAY)
Signal.Declare(Work.DOING)
local away = false          -- he is away from the add-on (AWAY)

-- The jobs that have not ended, a list for each rank in the order they were added; counts[rank] holds how many.
local queues = { {}, {}, {} }
local counts = { 0, 0, 0 }
local total = 0
local frameNumber = 0
local looks = 0             -- frames since the room was looked at
local runTo = RANKS         -- the lowest rank that runs now: the ranks after it rest (REST)
local stepping = nil        -- the job whose step runs now
-- The activities on the bar, a list for each rank in the order they were shown; activity.since is when.
local activities = { {}, {}, {} }
local activityCounts = { 0, 0, 0 }
local activityTotal = 0
local shownJob, shownFraction, shownLabel = nil, nil, nil    -- what "work shown" last told
local shownBehind = nil                                       -- and the fraction behind it
-- The overruns since the last tally, by job name in the order first met: how many lives, the worst and the sum.
-- Since the last tally: by job name in the order first met, its longest step (ms) and how many steps returned over
-- a millisecond past their deadline; by what he did, ms spent in it, ms of work, the longest frame and how many
-- frames passed their share by over a millisecond.
local jobNames, jobWorst, jobOver, jobN = {}, {}, {}, 0
-- Since the last tally (OTHERS): frames with work that took less for the add-on time used before it, those that
-- stood aside for it (no time left but the floor's), and the most used before the work in one such frame (ms).
local lessFrames, asideFrames, usedMost = 0, 0, 0
local doingMs, doingWork, doingWorst, doingOver = {}, {}, {}, {}
local doingSince = nil          -- the clock as `doing` began (its first frame's, at a UI load)
local tallyText = {}            -- the tally's parts, reused
local DOINGS = { "world", "menu", "trading", "combat", "map" }
for i = 1, #DOINGS do
  doingMs[DOINGS[i]], doingWork[DOINGS[i]], doingWorst[DOINGS[i]], doingOver[DOINGS[i]] = 0, 0, 0, 0
end
-- THE FRAMES' LENGTHS (above). SLOW_MS: a frame at the console's 57 to 60 a second is 16.7 to 17.5 ms, so one of 20
-- (50 a second) is longer than its own rate explains, and the add-on's 12 ms beside the game's own work made frames
-- of about 21 (47 a second, console.log 63578). HITCH_MS: three frames at 60 a second, a stutter the eye sees; the
-- "frames of 50 ms or more" Error Catcher counts, and the start Loop names as slow.
local SLOW_MS, HITCH_MS = 20, 50
local LEFT_MS = 5000            -- "the few seconds" after a trader's screen hides, where he felt the game chop
local ASKED_MS = 1000           -- a tab's rows and card are drawn again within half a second (stand-in: +221 ms)
local SETTLE_MS = 20000         -- the arrival: Loop.SETTLE_MS, and the 20 s Error Catcher leaves out of its frames
local SAY_EVERY_MS = 60000      -- the line at a menu's opening: at most one a minute
local LEFT, ASKED = "left", "asked"
local WINDOWS = { "world", "menu", "trading", "combat", "map", LEFT, ASKED }
local frames, slow, slowWith, slowWork, hitch, hitchWith = {}, {}, {}, {}, {}, {}
local lastAt, lastDoing, lastWork, lastLeft, lastAsked = nil, nil, nil, false, false   -- the frame before
local countFrom = 0             -- frames that began before this are the arrival's
local arriving = true           -- the next frame is the first since a UI load or a loading screen
local leftAt, askedAt, saidAt = nil, nil, nil   -- a menu left for the world; a screen's work asked; the last line
local Say                       -- writes the tally's line (Work.Tally, below)
local function Unframed()
  for i = 1, #WINDOWS do
    local w = WINDOWS[i]
    frames[w], slow[w], slowWith[w], slowWork[w], hitch[w], hitchWith[w] = 0, 0, 0, 0, 0, 0
  end
end
Unframed()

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
  if lived >= LIFE_LINE_MS or life.pastMs >= HITCH_MS then
    Log.Add("work W01", "\"%s\" %s after %.1f s and %.0f frame(s): its own %.0f ms in all, %.0f ms in its longest frame%s",
      job.name, reason, lived / 1000, life.frames, life.ownMs, life.longestMs, life.pastMs > 1
        and string.format("; a step %.0f ms past its deadline at the most", life.pastMs) or "")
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
    frames = 0, ownMs = 0, longestMs = 0, ranMs = 0, pastMs = 0,
  }
  job.life.ranMs, job.midway = job.life.addedMs, false
  if job.rank == Work.SCREEN then
    askedAt = job.life.addedMs
  end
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

-- Whether what he does is a menu of any kind: a trader's screen, the add-on's, or another of the game's.
local function Menu(what)
  return what == Work.MENU or what == Work.TRADING
end

function Work.Doing(what)
  if not SHARES[what] then
    error("Work.Doing: \"" .. tostring(what) .. "\" is none of Work.WORLD, Work.MENU, Work.TRADING, Work.COMBAT, Work.MAP", 2)
  end
  Work.WAITING.label = SHARES[what].waits or Work.WAITING.label
  local now = Clock.Ms()
  saidAt = saidAt or now          -- (the minute runs from the first word of what he does)
  if Menu(doing) and what == Work.WORLD then
    leftAt = now
  elseif Menu(what) and not Menu(doing) and now - saidAt >= SAY_EVERY_MS then
    Say()
  end
  local was = doing
  doingMs[doing], doing, doingSince = doingMs[doing] + now - (doingSince or now), what, now
  if was ~= what then
    Signal.Emit(Work.DOING, what)
  end
end

function Work.Fits(ms)
  local shares = SHARES[doing]
  return not (shares.light and ms > shares.rest)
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

-- Whether anything of a rank after `from` is there: a job, or an activity.
local function After(from)
  for rank = from + 1, RANKS do
    if counts[rank] > 0 or activityCounts[rank] > 0 then
      return true
    end
  end
  return false
end

function Work.Rests(rank)
  return away or rank > runTo
end

-- How many jobs are of a rank that runs now.
local function Running()
  local n = 0
  for rank = 1, runTo do
    n = n + counts[rank]
  end
  return n
end

-- The activity that holds the bar: one with `holds` that has been there since `since`; nil with none.
local function Holder(since)
  for rank = 1, RANKS do
    local list = activities[rank]
    for at = 1, activityCounts[rank] do
      if list[at].holds and list[at].since <= since then
        return list[at]
      end
    end
  end
  return nil
end

-- The first activity or labelled job in order, ranks 1 to `to`, there since `since`, other than `but`; with
-- `fractions`, only one whose progress is a number.
local function First(since, to, but, fractions)
  for rank = 1, to do
    local list = activities[rank]
    for at = 1, activityCounts[rank] do
      local a = list[at]
      if a ~= but and a.since <= since and (not fractions or type(a.progress) == "number") then
        return a, a.progress
      end
    end
    local queue = queues[rank]
    for at = 1, counts[rank] do
      local job = queue[at]
      if job.label and job.life.addedMs <= since and (not fractions or type(job.progress) == "number") then
        return job, job.progress
      end
    end
  end
  return nil, nil
end

-- The ranks whose work shows now: in combat and on the map a screen's work alone runs.
local function ShowsTo()
  return SHARES[doing].rest == 0 and Work.SCREEN or runTo
end

function Work.Shown()
  if away or (total == 0 and activityTotal == 0) then
    return nil, nil
  end
  local since = Clock.Ms() - SHOW_AFTER_MS
  local holder = activityTotal > 0 and Holder(since)
  if holder then
    return holder, holder.progress
  end
  local to = ShowsTo()
  local shown, fraction = First(since, to)
  if shown then
    return shown, fraction
  end
  if After(runTo) then
    return Work.PAUSED, nil
  elseif After(to) then
    return Work.WAITING, nil
  end
  return nil, nil
end

function Work.Behind()
  if away or activityTotal == 0 then
    return nil, nil
  end
  local since = Clock.Ms() - SHOW_AFTER_MS
  local holder = Holder(since)
  if not holder then
    return nil, nil
  end
  return First(since, ShowsTo(), holder, true)
end

-- Tells "work shown" where what is shown, its label or its fraction, or the fraction behind it, is another than was
-- last told.
local function TellShown()
  local shown, fraction = Work.Shown()
  local label = shown and shown.label
  local _, behind = Work.Behind()
  if shown ~= shownJob or fraction ~= shownFraction or label ~= shownLabel or behind ~= shownBehind then
    shownJob, shownFraction, shownLabel, shownBehind = shown, fraction, label, behind
    Signal.Emit("work shown", shown, fraction)
  end
end

-- The first job in order that has had no step in this frame.
local function Next()
  for rank = 1, runTo do
    local queue = queues[rank]
    for at = 1, counts[rank] do
      if queue[at].life.steppedIn ~= frameNumber then
        return queue[at]
      end
    end
  end
  return nil
end

-- Of the jobs other than `first` (nil: of all) of ranks up to `to`, the one that last ran (or was added) longest
-- ago, where that is over WAITED_MOST_MS before `now`; nil with none. Of two that waited the same, the one before in
-- order.
local function Waited(now, first, to)
  local found, since = nil, now - WAITED_MOST_MS
  for rank = 1, to do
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
  if now - deadline > life.pastMs then
    life.pastMs = now - deadline
  end
end

-- A learned rate moved toward what a step showed: at once upward, by DOWN downward.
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
    local finished = job.each(job, deadline)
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
  stepping = job
  if job.each then
    ran, finished, units = Guard.Call(name, Pieces, job, deadline, RATE[name])
    stepping = nil
    if ran and units == 0 and not finished and not life.cancelling then
      return began
    end
  else
    ran, finished = Guard.Call(name, job.step, job, deadline)
    stepping, frameRan = nil, true
  end
  local now = Clock.Ms()
  if units and units > 0 and now > began then
    RATE[name] = Learn(RATE[name], (now - began) / units)
  end
  CountStep(job, began, now, deadline)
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

-- One window's frames in words: how many, the slow ones and the hitches, with the add-on's work and with none.
local function Framed(w)
  return string.format("%.0f frames, slow %.0f (%.0f with its work, %.0f ms of it; %.0f with none), hitches %.0f "
    .. "(%.0f with its work; %.0f with none)", frames[w], slow[w], slowWith[w], slowWork[w], slow[w] - slowWith[w],
    hitch[w], hitchWith[w], hitch[w] - hitchWith[w])
end

-- Starts the count again, as a line is written.
local function Restart()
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
  jobN, lessFrames, asideFrames, usedMost = 0, 0, 0, 0
  Unframed()
end

-- Writes the frames since the last line as one line, and starts the count again: by what he did, its time, the
-- work done in it, its longest frame, the frames over its share and the frames' lengths; the two windows' frames;
-- by job, its longest step and the steps over a millisecond past their deadline. Nothing where no step ran and no
-- frame was slow, or where the support log is off.
function Say()
  local now = Clock.Ms()
  doingMs[doing], doingSince, saidAt = doingMs[doing] + now - (doingSince or now), now, now
  local slowAny = slow.world + slow.menu + slow.trading + slow.combat + slow.map
  if Log.On() and (jobN > 0 or slowAny > 0) then
    for i = 1, #DOINGS do
      local d = DOINGS[i]
      tallyText[i] = string.format("%s %.0f s, %.0f ms of work, longest frame %.0f ms, %.0f over its share, %s", d,
        doingMs[d] / 1000, doingWork[d], doingWorst[d], doingOver[d], Framed(d))
    end
    tallyText[#DOINGS + 1] = string.format("the %.0f s after a menu was left for the world: %s", LEFT_MS / 1000,
      Framed(LEFT))
    tallyText[#DOINGS + 2] = string.format("the %.0f s after a screen asked for its figures: %s", ASKED_MS / 1000,
      Framed(ASKED))
    local parts = #DOINGS + 2
    for k = 1, jobN do
      local name = jobNames[k]
      tallyText[parts + k] = string.format("\"%s\" %.0f ms, %.0f", name, jobWorst[name], jobOver[name])
    end
    Log.Add("work W02", "frames (shares: trading %.0f ms, menu %.0f, world %.0f, combat 0, map 0, a screen's work %.0f; slow: %.0f ms or more, "
      .. "a hitch: %.0f or more): %s; add-on time used before its work: %.0f frame(s) took less for it and %.0f stood "
      .. "aside, the most used before it in one frame %.0f ms; by job, its longest step and its steps past their "
      .. "deadline: %s", SHARES[Work.TRADING].rest, SHARES[Work.MENU].rest, SHARES[Work.WORLD].rest, SCREEN_MS, SLOW_MS, HITCH_MS,
      table.concat(tallyText, "; ", 1, parts), lessFrames, asideFrames, usedMost,
      jobN > 0 and table.concat(tallyText, "; ", parts + 1, parts + jobN) or "none")
  end
  Restart()
end

function Work.Tally()
  Say()
  lastAt, arriving = nil, true      -- (the world is left: the next frame's length is a loading screen's)
end

-- Looks at the room once in LOOK_FRAMES frames; the lowest rank that runs follows the room, whoever looked.
local function LookAtRoom()
  looks = looks + 1
  if looks >= LOOK_FRAMES then
    looks = 0
    Room.Look()
  end
end

Signal.On("room changed", function(room)
  runTo = room == Room.FULL and Work.SCREEN or room == Room.TIGHT and Work.FRESH or Work.BACKGROUND
end)

-- One frame's length counted in a window: slow or a hitch, with the add-on's work (its ms) or with none (nil).
local function Count(w, took, work)
  frames[w] = frames[w] + 1
  if took >= SLOW_MS then
    slow[w] = slow[w] + 1
    if work then
      slowWith[w], slowWork[w] = slowWith[w] + 1, slowWork[w] + work
    end
    if took >= HITCH_MS then
      hitch[w], hitchWith[w] = hitch[w] + 1, hitchWith[w] + (work and 1 or 0)
    end
  end
end

-- The frame before's whole length, from its start to this one's, counted where that frame began.
local function Measure()
  local now = Clock.Ms()
  if not lastAt and arriving then
    countFrom, arriving = now + SETTLE_MS, false
  elseif lastAt and lastAt >= countFrom then
    local took = now - lastAt
    Count(lastDoing, took, lastWork)
    if lastLeft then
      Count(LEFT, took, lastWork)
    end
    if lastAsked then
      Count(ASKED, took, lastWork)
    end
  end
  lastAt, lastDoing, lastWork = now, doing, nil
  lastLeft = leftAt ~= nil and now - leftAt < LEFT_MS
  lastAsked = askedAt ~= nil and now - askedAt < ASKED_MS
end

-- As a frame begins: its length measured while the support log is on, and the room looked at.
local function Begins()
  if Log.On() then
    Measure()
  else
    lastAt = nil      -- (off: no frame is measured)
  end
  LookAtRoom()
end

-- A share less the add-on time already used in the frame (OTHERS), never below 0.
local function Left(share, used)
  return share > used and share - used or 0
end

-- The ms handed to the frame's first job and to the jobs below rank SCREEN, after OTHERS; counted for the tally.
local function Handed(shares, screen, usedMs)
  local used = usedMs and usedMs > 0 and usedMs or 0
  local handed = Left(screen and shares.screen or shares.rest, used)
  if used > 0 then
    lessFrames, asideFrames = lessFrames + (handed > 0 and 1 or 0), asideFrames + (handed > 0 and 0 or 1)
    usedMost = used > usedMost and used or usedMost
  end
  return handed, Left(shares.rest, used)
end

-- The frame's work counted by what he does: its ms, its longest frame, a frame over its share.
local function Spent(began, screen, shares)
  local spent = Clock.Ms() - began
  doingWork[doing], lastWork = doingWork[doing] + spent, spent
  if spent > doingWorst[doing] then
    doingWorst[doing] = spent
  end
  if spent > (screen and shares.screen or shares.rest) + 1 then
    doingOver[doing] = doingOver[doing] + 1
  end
end

function Work.Away(on)
  on = on == true
  if on ~= away then
    away, lastAt = on, nil      -- (back, the first frame's length is not one frame's: it is not counted)
    Signal.Emit(Work.AWAY, on)
  end
end

-- The job the floor gives a step in this frame, nil with none: with time handed, of the jobs behind the first; with none
-- left after OTHERS, of any job that may run now, so a frame used up by other add-ons every time starves nothing. While
-- the first is midway, it alone, and in every frame others used up: at one step in WAITED_MOST_MS a piece of two hundred ms
-- would take a minute.
local function Floored(now, handed, shares, screen)
  local first = Next()
  if handed == 0 and first.midway then
    return first
  end
  local waited = (shares.rest > 0 or (screen and handed == 0))
    and Waited(now, handed > 0 and first or nil, shares.rest > 0 and runTo or Work.SCREEN)
  return not first.midway and waited or nil
end

function Work.Frame(usedMs)
  if stepping then
    return
  end
  if away then
    if shownJob then
      TellShown()               -- (once: what showed is taken off)
    end
    return
  end
  Begins()
  if total == 0 then
    if shownJob or activityTotal > 0 then
      TellShown()
    end
    return
  end
  local shares, screen = SHARES[doing], counts[Work.SCREEN] > 0
  if (shares.rest == 0 or Running() == counts[Work.SCREEN]) and not screen then
    TellShown()
    return
  end
  if doing == Work.TRADING then
    local began = Clock.Ms()
    local ran, settled = Guard.Call(COLLECTOR, Collector.Settle)
    if ran and settled then
      local spent = Clock.Ms() - began
      doingWork[doing], doingWorst[doing], lastWork = doingWork[doing] + spent, math.max(spent, doingWorst[doing]), spent
      doingOver[doing] = doingOver[doing] + (spent > SCREEN_MS + 1 and 1 or 0)
      return
    end
  end
  frameNumber, frameRan = frameNumber + 1, false
  local now = Clock.Ms()
  local began = now
  doingSince = doingSince or now
  local handed, restMs = Handed(shares, screen, usedMs)
  local deadline, rest = now + handed, now + restMs
  local waited = Floored(now, handed, shares, screen)
  if waited then          -- (FLOOR_SHARE_MS within the share; where OTHERS left none, FLOOR_SHARE_MS all the same)
    now = Step(waited, now, (now + FLOOR_SHARE_MS < rest or rest <= now) and now + FLOOR_SHARE_MS or rest, shares.rest)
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
  Spent(began, screen, shares)
  TellShown()
end

GM.Work = Work
