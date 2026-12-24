-- Collector: the pacing of Lua's garbage collector beside the add-on's work, and the only caller of
-- collectgarbage in the add-on. Work makes garbage; what the collector frees late, the console's memory pool
-- gives back only in part. So while jobs run the collector is stepped a little every frame, which frees
-- garbage as it is made and costs no long frame.
--
--   Collector.Began()     Work calls it as work begins on an idle scheduler: the heap as it stands is the level
--   Collector.Pace()      Work.Frame calls it after a frame's steps: where the heap stands over the level, the
--                         collector is stepped for about a millisecond. It never runs a full collection
--   Collector.Settle()    Work.Frame calls it before a frame's steps: where a full collection is owed it runs
--                         now and true is returned, and that frame runs no step
--   Collector.Ask()       asks for one whole round of the collector in steps: from now on each Pace steps it wherever the
--                         heap stands, until a round that began after this has ended, so all that was garbage at the
--                         ask is freed. For work that makes much garbage of one shape: what it makes next takes the
--                         room of what it made before, where the pool would keep both (capture/Upkeep's merges)
--   Collector.Asked() -> waiting, lapsed   whether that round is still to end; and how many rounds were given up since the
--                         add-on loaded: ASK_FRAMES_MOST frames went by, or the collector refuses steps
--   Collector.Full()      two full collections at once, for the room gate to call before it refuses work
--   Collector.Heap()      the whole Lua heap in MB (the game's own UI and every add-on), nil where unread
--   Collector.Set(fn)     the collector's function: collectgarbage, or a test's stand-in for it
--
-- The rules:
--   1. The level is the heap as the work began. It follows the heap down, and a full collection sets it anew.
--   2. Steps run only while the heap stands STEP_FROM_MB over the level: garbage the work did not make is left
--      to the game's own collector.
--   3. Where the heap still stands FULL_FROM_MB over the level after the steps, they did not keep up: one full
--      collection is owed, and runs in a frame of its own.
--   4. A round that was under way as another was asked for may have passed by what is garbage since: then two ends are
--      waited for, else one.
--   5. A reading that failed is no reading: nothing is changed by it.
--
-- What was measured on the console, by the old add-on (its GuildSalesLedgerQueryActions.lua): a full collection
-- is a frame of 40 to 95 ms whatever frame it is given, and the first after a release often frees nothing, so
-- Full runs two; a call of "step" takes well under a millisecond and does one small piece of work whatever its
-- size, so many are made in a frame, by the clock.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log

local Collector = {}

local STEP_FROM_MB = 1          -- the heap this far over the level is stepped at
local STEP_TICKS_MS = 2         -- steps stop when the clock has moved this far: it reads whole milliseconds, so
                                -- two ticks are between one and two milliseconds
local STEP_SIZE = 1000          -- the size handed to each step
local STEP_CALLS_MOST = 400     -- the most steps in one frame, whatever the clock says
local ASK_FRAMES_MOST = 600     -- the frames an ask waits: a round takes about 82 (108 rounds in 10.7 s of steps at 1.2 ms
                                -- a frame, the old add-on's count on the console), two at the most are waited for
local FULL_FROM_MB = 6          -- the heap this far over the level after the steps owes a full collection

local gc = collectgarbage
local level = nil               -- MB: where the pacing counts from; nil until a reading succeeds
local owed = false              -- a full collection is owed
local refused = false           -- the collector threw on "step": it is asked no more
local ends = 0                  -- how many rounds' ends the ask still waits for; 0: none is asked for
local askFrames, lapsed = 0, 0  -- the frames paced since the ask; the asks given up
local between = false           -- the last step ended a round and none has begun another

local function Read()
  local ran, kb = pcall(gc, "count")
  if ran and type(kb) == "number" and kb > 0 then
    return kb / 1024
  end
  return nil
end

function Collector.Heap()
  return Read()
end

function Collector.Set(fn)
  gc = fn
end

function Collector.Began()
  level = Read()
  owed = false
end

-- Steps the collector until the clock has moved STEP_TICKS_MS, a cycle has ended, or STEP_CALLS_MOST calls.
local function Step()
  local began = Clock.Ms()
  for _ = 1, STEP_CALLS_MOST do
    local ran, ended = pcall(gc, "step", STEP_SIZE)
    if not ran then
      refused = true
      Log.Add("mem M03", "the collector refuses steps (%s): none is asked for again", tostring(ended))
      return
    end
    between = ended == true
    if between and ends > 0 then
      ends = ends - 1
    end
    if between or Clock.Ms() - began >= STEP_TICKS_MS then
      return
    end
  end
end

function Collector.Ask()
  ends, askFrames = between and 1 or 2, 0
end

function Collector.Asked()
  return ends > 0, lapsed
end

-- A frame of an ask gone by: it is given up past ASK_FRAMES_MOST, or where no step can be made.
local function Waits()
  askFrames = askFrames + 1
  if refused or askFrames > ASK_FRAMES_MOST then
    ends, lapsed = 0, lapsed + 1
  end
end

function Collector.Pace()
  if ends > 0 then
    Waits()
  end
  local heap = Read()
  if not heap then
    return
  end
  if not level or heap < level then
    level = heap
  end
  if refused or (ends == 0 and heap <= level + STEP_FROM_MB) then
    return
  end
  Step()
  heap = Read()
  if not heap then
    return
  end
  if heap < level then
    level = heap
  elseif heap > level + FULL_FROM_MB then
    owed = true
  end
end

function Collector.Settle()
  if not owed then
    return false
  end
  gc("collect")
  level = Read() or level
  owed, ends, between = false, 0, true
  return true
end

function Collector.Full()
  gc("collect")
  gc("collect")
  level = Read() or level
  owed, ends, between = false, 0, true
end

GM.Collector = Collector
