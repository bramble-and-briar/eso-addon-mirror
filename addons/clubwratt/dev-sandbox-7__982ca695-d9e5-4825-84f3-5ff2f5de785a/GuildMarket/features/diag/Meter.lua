-- Meter: whose memory it is. The add-on pool and the Lua heap are read as the add-on's code is entered from the
-- game and again as it returns (Guard.Doors: the outermost entry only, so a door inside a door is that door's),
-- and the change is summed by the door's label. The pool is also read round each guarded call made directly
-- inside a door (a job's step inside the frame's update, a cell inside the table's drawing) and summed by that
-- call's label: a line names the calls whose pool moved most since the line before ("within the doors, by call"). Nothing else runs while the add-on's code runs, so what moved
-- inside a door is that entry's own, the game's functions it called included; the pool's change over a stretch
-- less that sum came from outside the add-on's code: the game, other add-ons, the collector giving back.
--
-- The question its lines answer: where did the pool go in this UI load, and how much of it was the add-on's?
-- (T1: the pool's growth after the load event over a session; T2: the heap a door made.)
--
--   mem: at the add-on's load event the pool stood at 45.30 MB and the Lua heap at 120.4 MB; the meter counts
--        from here
--   mem: arrived (the first arrival of this UI load): the pool 52.10 MB (+6.80 since the load event), the heap
--        131.0 MB
--   mem: settled, 20 s after arriving: the pool 57.40 MB (+5.30 since arriving, +12.10 since the load event), ...
--   mem: the pool rose 47.20 -> 48.35 MB (+1.15) in 34 s, 47.00 at its lowest between, +3.05 since the load
--        event; the heap 121.0 -> 125.6 MB (+4.6); inside the add-on's doors +0.90 MB (heap +5.1) in 2,040
--        entries of 61 ms: frame +0.70 (heap +4.0, 2,031 entries, 55 ms), arrived +0.20 (...); outside them
--        +0.25 MB (heap -0.5); jobs under way 1 ("market reading")
--   mem: the UI goes: since the load event the pool 45.30 -> 61.20 MB (+15.90) in 1,812 s over 14 lines, the
--        heap 120.4 -> 140.2 MB; inside the add-on's doors +9.10 MB (heap +210.5) in 108,000 entries of 41.2 s:
--        ...; outside them +6.80 MB
--   code: the pool stood at 15.20 MB as diag's first file ran (after 52 of the add-on's modules, every layer
--        below the features) and at 45.30 MB at the add-on's load event (+30.10: the add-on's later files,
--        every later add-on's files and every add-on's saved data)
--
-- A line is written where the pool stands STEP_MB over the last line's figure, or BACK_MB over its lowest since
-- that line after falling; it is looked at as each outermost door returns (the frame's update is one, so every
-- frame). A door makes no garbage: numbers summed into tables keyed by the doors' labels, the code's own texts.
-- Where the game gives no pool reading as this file runs, nothing of the meter is set and it writes nothing.
--
-- Meter publishes one function, for diag's own trail; nothing outside diag uses it, and the folder can be taken out
-- whole:
--   Meter.Hear(frame, call)   frame(ms) as each frame's update returns, with its milliseconds; call(label) as each
--                             call made directly inside a door returns
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Guard = GM.Guard
local Signal = GM.Signal
local Work = GM.Work
local Loop = GM.Loop
local Memory = GM.Memory

local Meter = {}

local STEP_MB = 1           -- a line where the pool stands this far over the last line's figure
local BACK_MB = 3           -- or this far over its lowest since that line, having fallen
local DOORS_NAMED = 6       -- doors named on a line, the largest change of pool first
local SESSION_NAMED = 10    -- and on the line as the UI goes
local WITHIN_NAMED = 8      -- calls within the doors named on a line

local FRAME = "frame"       -- the door of the frame's update (Loop's Events.Every)
local onFrame, onCall = nil, nil   -- Meter.Hear's
local abs = math.abs

-- A change as a line words it: what rounds to nothing is 0, never "-0.00".
local function Mb(value)
  return abs(value) < 0.005 and 0 or value
end
local function HeapMb(value)
  return abs(value) < 0.05 and 0 or value
end

-- What the doors did: by label, the pool's and the heap's change in MB, the milliseconds and the entries.
-- `stretch` since the last line, `session` since the load event (the stretches folded in at each line).
local function Sums()
  return { pool = {}, heap = {}, ms = {}, calls = {} }
end
local stretch, session = Sums(), Sums()
local within, withinPool = { pool = {}, calls = {} }, nil   -- the same for the calls made directly inside a door

local atPool, atHeap, atMs = nil, 0, 0          -- read as the outermost door was entered
local markPool, markHeap, markMs, low = nil, 0, 0, 0   -- the last line's figures, and the lowest since
local loadPool, loadHeap, loadMs = nil, 0, 0     -- at the load event
local arrivePool = nil                           -- at the first arrival
local lines = 0

-- At diag's first file: the pool, the heap and how many of the add-on's modules had loaded before it.
local filePool = Memory.Pool()
local fileHeap = Memory.Heap()
local fileModules = 0
for _, module in pairs(GM) do
  if type(module) == "table" then
    fileModules = fileModules + 1
  end
end

local function Heap(otherwise)
  return Memory.Heap() or otherwise
end

local function Add(sums, label, pool, heap, ms)
  sums.pool[label] = (sums.pool[label] or 0) + pool
  sums.heap[label] = (sums.heap[label] or 0) + heap
  sums.ms[label] = (sums.ms[label] or 0) + ms
  sums.calls[label] = (sums.calls[label] or 0) + 1
end

-- The doors of one set of sums as text, the largest change of pool first, and the sums over every door.
local names, byPool = {}, nil
local function Larger(a, b)
  local pa, pb = abs(byPool[a]), abs(byPool[b])
  if pa ~= pb then
    return pa > pb
  end
  return a < b
end

local function Doors(sums, most)
  local count, pool, heap, ms, calls = 0, 0, 0, 0, 0
  for label, n in pairs(sums.calls) do
    if n > 0 then
      count = count + 1
      names[count] = label
      pool, heap, ms, calls = pool + sums.pool[label], heap + sums.heap[label], ms + sums.ms[label], calls + n
    end
  end
  for i = count + 1, #names do
    names[i] = nil
  end
  byPool = sums.pool
  table.sort(names, Larger)
  local text, rest, restPool = "", 0, 0
  for i = 1, count do
    local label = names[i]
    if i <= most then
      text = text .. (i > 1 and ", " or "") .. Text.Format("%s %+.2f (heap %+.1f, %s entries, %.0f ms)", label,
        Mb(sums.pool[label]), HeapMb(sums.heap[label]), Text.Count(sums.calls[label]), sums.ms[label])
    else
      rest, restPool = rest + 1, restPool + sums.pool[label]
    end
  end
  if rest > 0 then
    text = text .. Text.Format(", %s other doors %+.2f together", Text.Count(rest), Mb(restPool))
  end
  return count > 0 and text or "none entered", pool, heap, ms, calls
end

-- The stretch's sums folded into the session's and emptied in place (a key there is set, none added).
local function Fold()
  for label, n in pairs(stretch.calls) do
    if n > 0 then
      session.pool[label] = (session.pool[label] or 0) + stretch.pool[label]
      session.heap[label] = (session.heap[label] or 0) + stretch.heap[label]
      session.ms[label] = (session.ms[label] or 0) + stretch.ms[label]
      session.calls[label] = (session.calls[label] or 0) + n
      stretch.pool[label], stretch.heap[label], stretch.ms[label], stretch.calls[label] = 0, 0, 0, 0
    end
  end
end

local function Jobs()
  local job = Work.Shown()
  return Text.Format("%s%s", Text.Count(Work.Count()), job and (" (\"" .. tostring(job.name) .. "\" shown)") or "")
end

-- A call made directly inside a door (a job's step in the frame, a cell in the table's drawing): the pool round it.
local function EnterWithin()
  withinPool = Memory.Pool()
end

local function LeaveWithin(label)
  if onCall then
    onCall(label)
  end
  local pool = Memory.Pool()
  if pool and withinPool then
    within.pool[label] = (within.pool[label] or 0) + pool - withinPool
    within.calls[label] = (within.calls[label] or 0) + 1
  end
end

-- The calls within the doors since the last line whose pool moved most, as text; their sums are then emptied.
local function Within()
  local count = 0
  for label, n in pairs(within.calls) do
    if n > 0 and abs(within.pool[label]) >= 0.005 then
      count = count + 1
      names[count] = label
    end
  end
  for i = count + 1, #names do
    names[i] = nil
  end
  byPool = within.pool
  table.sort(names, Larger)
  local text = ""
  for i = 1, count < WITHIN_NAMED and count or WITHIN_NAMED do
    text = text .. (i > 1 and ", " or "") .. Text.Format("%s %+.2f (%s)", names[i], within.pool[names[i]],
      Text.Count(within.calls[names[i]]))
  end
  for label in pairs(within.calls) do
    within.pool[label], within.calls[label] = 0, 0
  end
  return count > 0 and text or "none that moved it"
end

-- One line for the stretch since the last, and a new stretch begun.
local function Line(said, pool)
  local heap, now = Heap(markHeap), Clock.Ms()
  local text, inPool, inHeap, inMs, inCalls = Doors(stretch, DOORS_NAMED)
  Fold()
  lines = lines + 1
  Log.Add("mem", "the pool %s %.2f -> %.2f MB (%+.2f) in %.0f s, %.2f at its lowest between, %+.2f since the load " ..
    "event; the heap %.1f -> %.1f MB (%+.1f); inside the add-on's doors %+.2f MB (heap %+.1f) in %s entries of " ..
    "%.0f ms: %s; within the doors, by call: %s; outside them %+.2f MB (heap %+.1f); jobs under way %s",
    said, markPool, pool, Mb(pool - markPool), (now - markMs) / 1000, low, Mb(pool - loadPool), markHeap, heap,
    HeapMb(heap - markHeap), Mb(inPool), HeapMb(inHeap), Text.Count(inCalls), inMs, text, Within(),
    Mb(pool - markPool - inPool), HeapMb(heap - markHeap - inHeap), Jobs())
  markPool, markHeap, markMs, low = pool, heap, now, pool
end

local function Look(pool)
  if pool < low then
    low = pool
  end
  if pool - markPool >= STEP_MB then
    Line("rose", pool)
  elseif pool - low >= BACK_MB then
    Line("came back up from its lowest", pool)
  end
end

local function Enter()
  atPool, atHeap, atMs = Memory.Pool(), Heap(0), Clock.Ms()
end

local function Leave(label)
  local pool = Memory.Pool()
  if not pool or not atPool then
    return
  end
  local ms = Clock.Ms() - atMs
  Add(stretch, label, pool - atPool, Heap(atHeap) - atHeap, ms)
  if onFrame and label == FRAME then
    onFrame(ms)
  end
  if markPool then
    Look(pool)
  end
end

local function Loaded()
  local pool = Memory.Pool()
  if not pool then
    return
  end
  local heap = Heap(0)
  loadPool, loadHeap, loadMs = pool, heap, Clock.Ms()
  markPool, markHeap, markMs, low = pool, heap, loadMs, pool
  Log.Add("mem", "at the add-on's load event the pool stood at %.2f MB and the Lua heap at %.1f MB; the meter " ..
    "counts from here", pool, heap)
  Log.Add("code", "the pool stood at %.2f MB as diag's first file ran (after %s of the add-on's modules, every " ..
    "layer below the features) and at %.2f MB at the add-on's load event (%+.2f: the add-on's later files, every " ..
    "later add-on's files and every add-on's saved data); the heap %.1f -> %.1f MB", filePool, Text.Count(fileModules),
    pool, pool - filePool, fileHeap or 0, heap)
end

local function Arrived(first)
  local pool = Memory.Pool()
  if not pool or not loadPool then
    return
  end
  if first then
    arrivePool = pool
  end
  Log.Add("mem", "arrived (%s): the pool %.2f MB (%+.2f since the load event), the heap %.1f MB",
    first and "the first arrival of this UI load" or "again, after a loading screen", pool, pool - loadPool, Heap(0))
end

local function Settled()
  local pool = Memory.Pool()
  if not pool or not loadPool then
    return
  end
  Log.Add("mem", "settled, %.0f s after arriving: the pool %.2f MB (%+.2f since arriving, %+.2f since the load " ..
    "event), the heap %.1f MB", Loop.SETTLE_MS / 1000, pool, pool - (arrivePool or pool), pool - loadPool, Heap(0))
end

local function Goes()
  local pool = Memory.Pool()
  if not pool or not loadPool then
    return
  end
  Line("as the UI goes", pool)
  local text, inPool, inHeap, inMs, inCalls = Doors(session, SESSION_NAMED)
  local heap = Heap(loadHeap)
  Log.Add("mem", "the UI goes: since the load event the pool %.2f -> %.2f MB (%+.2f) in %.0f s over %s lines, the " ..
    "heap %.1f -> %.1f MB; inside the add-on's doors %+.2f MB (heap %+.1f) in %s entries of %.1f s: %s; outside " ..
    "them %+.2f MB (heap %+.1f)", loadPool, pool, Mb(pool - loadPool), (Clock.Ms() - loadMs) / 1000,
    Text.Count(lines), loadHeap, heap, Mb(inPool), HeapMb(inHeap), Text.Count(inCalls), inMs / 1000, text,
    Mb(pool - loadPool - inPool), HeapMb(heap - loadHeap - inHeap))
end

if filePool then
  Guard.Doors(Enter, Leave, EnterWithin, LeaveWithin)
  Signal.On(Loop.LOADED, Loaded)
  Signal.On(Loop.ARRIVED, Arrived)
  Signal.On(Loop.SETTLED, Settled)
  Signal.On(Loop.GOES, Goes)
end

function Meter.Hear(frame, call)
  onFrame, onCall = frame, call
end

GM.Meter = Meter
