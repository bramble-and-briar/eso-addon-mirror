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
--   mem M01: Guild Market 1.0.21: at the add-on's load event the pool stood at 45.30 MB of 100 (the game's size; work
--        rests from 80, halts from 85) and the Lua heap at 120.4 MB; the meter counts from here (the version is
--        base/Root's, so an export says which build each UI load ran)
--   mem M01: arrived (the first arrival of this UI load): the pool 52.10 MB (+6.80 since the load event), the heap
--        131.0 MB
--   mem M01: settled, 20 s after arriving: the pool 57.40 MB (+5.30 since arriving, +12.10 since the load event), ...
--   mem M01: the pool rose 47.20 -> 48.35 MB (+1.15) in 34 s, 47.00 at its lowest between, +3.05 since the load
--        event; the heap 121.0 -> 125.6 MB (+4.6); inside the add-on's doors +0.90 MB (heap +5.1) in 2,040
--        entries of 61 ms: frame +0.70 (heap +4.0, 2,031 entries, 55 ms), arrived +0.20 (...); outside them
--        +0.25 MB (heap -0.5); jobs under way 1 ("market reading")
--   mem M01: the UI goes: since the load event the pool 45.30 -> 61.20 MB (+15.90) in 1,812 s over 14 lines, the
--        heap 120.4 -> 140.2 MB; inside the add-on's doors +9.10 MB (heap +210.5) in 108,000 entries of 41.2 s:
--        ...; outside them +6.80 MB
--   mem M06: as the UI goes, the calls made directly inside a door by the heap they grew, the garbage they made at
--        the least: scan: a page 9.20 MB (the pool +6.54, 637 calls), the sale rates 4.10 MB (+2.69, 501), ...; 31
--        other calls 1.20 MB together; 21.40 MB in all, the pool +14.90 inside them; the collector's steps let go
--        18.30 MB of the heap, and the pool moved -0.02 MB inside them
--   mem M07: as the UI goes, what each use cost the pool, the first time in this UI load and at a repeat: a tooltip laid as the
--        cursor rested: the first +0.412 MB (heap +0.08), the next 9 +0.060 each (heap +0.01), 60 later +0.021 each (heap
--        +0.01); of these an item not laid before +0.055 each (31), one laid before +0.004 each (29); the table's drawing:
--        ...; the bar as it changed: ...
--   code K02: the pool stood at 12.10 MB as the add-on's first file ran: every add-on loaded before it, its own screens'
--        layouts (the manifest lists those first) and what earlier UI loads left
--   code K01: the pool stood at 15.20 MB as diag's first file ran (after 52 of the add-on's modules, every layer
--        below the features) and at 45.30 MB at the add-on's load event (+30.10: the add-on's later files,
--        every later add-on's files and every add-on's saved data)
--
-- A line is written where the pool stands STEP_MB over the last line's figure, or BACK_MB over its lowest since
-- that line after falling, and LINE_GAP_MS at the least after the line before it: a pool that rises a megabyte a
-- frame (the log's own View logs dialog made anew at every line: console.log 59058-59078, 22 lines in 22 frames,
-- each line feeding the next) is one line with the whole rise. It is looked at as each outermost door returns (the
-- frame's update is one, so every frame). A door makes no garbage: numbers summed into tables keyed by the doors' labels, the code's own texts.
-- Where the game gives no pool reading as this file runs, nothing of the meter is set and it writes nothing.
--
-- It runs only where the support log is on (base/Log.On: LibConsoleLogger loaded and enabled as the add-on loaded,
-- game/Logger). The doors are watched from this file on, so that the load event's own door is counted as it always
-- was; at the load event, with the support log off, the watch is taken away, and from then on an entry into the
-- add-on reads no pool and costs one comparison, and nothing is summed or written.
--
-- Meter publishes one function, for diag's own trail; nothing outside diag uses it, and the folder can be taken out
-- whole:
--   Meter.Hear(frame, call)   frame(ms) as each frame's update returns, with its milliseconds; call(label) as each
--                             call made directly inside a door returns
--   Meter.Doors(door)         door(label, ms, at) as each outermost door returns: its milliseconds and the clock as
--                             it was entered (diag's Hitches)
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Guard = GM.Guard
local Signal = GM.Signal
local Work = GM.Work
local Loop = GM.Loop
local Memory = GM.Memory
local Tooltips = GM.Tooltips
local Room = GM.Room

local Meter = {}

local STEP_MB = 1           -- a line where the pool stands this far over the last line's figure
local BACK_MB = 3           -- or this far over its lowest since that line, having fallen
local LINE_GAP_MS = 10000   -- and this long after the line before it, at the least
local DOORS_NAMED = 6       -- doors named on a line, the largest change of pool first
local SESSION_NAMED = 10    -- and on the line as the UI goes
local WITHIN_NAMED = 8      -- calls within the doors named on a line

local FRAME = "frame"       -- the door of the frame's update (Loop's Events.Every)
local onFrame, onCall = nil, nil   -- Meter.Hear's
local onDoor = nil                 -- Meter.Doors'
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
-- The calls inside the doors over the whole UI load: the heap each grew (the positive changes summed: the garbage
-- made, at the least, since the game's collector may run inside a call), the heap each let go (the negative ones:
-- the collector's own steps), the pool's change and the calls. Never emptied; written as the UI goes (M06).
local account = { grew = {}, freed = {}, pool = {}, calls = {} }
local withinHeap = nil
local COLLECTOR = "the collector"   -- Work's label for Collector.Pace's call inside the frame
local ACCOUNT_NAMED = 12            -- calls named on the M06 line

-- What the uses that raise the pool with no heap under them cost (round 2, C1): by the label of the door, or of the call
-- directly inside one, each use's change of the pool and the heap, the first of the UI load, the 2nd to the 10th and the later.
local USES = {
  { label = "the table's cursor, rested", name = "a tooltip laid as the cursor rested", laid = {}, new = { 0, 0 }, again = { 0, 0 } },
  { label = "the table's drawing", name = "the table's drawing" },
  { label = "a listener of \"work shown\"", name = "the bar as it changed" },
}
local SOON = 10
local useOf = {}
for _, use in ipairs(USES) do
  use.n, use.pool, use.heap = 0, { 0, 0, 0 }, { 0, 0, 0 }
  useOf[use.label] = use
end

local atPool, atHeap, atMs = nil, 0, 0          -- read as the outermost door was entered
local markPool, markHeap, markMs, low = nil, 0, 0, 0   -- the last line's figures, and the lowest since
local loadPool, loadHeap, loadMs = nil, 0, 0     -- at the load event
local arrivePool = nil                           -- at the first arrival
local lines = 0
local lineMs = nil                               -- when the last line of a rise was written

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
  withinPool, withinHeap = Memory.Pool(), Memory.Heap()
end

-- A call's heap and pool into the UI load's account.
local function Account(label, pool, heap)
  local grew = heap and withinHeap and heap - withinHeap or 0
  account.grew[label] = (account.grew[label] or 0) + (grew > 0 and grew or 0)
  account.freed[label] = (account.freed[label] or 0) + (grew < 0 and -grew or 0)
  account.pool[label] = (account.pool[label] or 0) + pool - withinPool
  account.calls[label] = (account.calls[label] or 0) + 1
end

-- A use counted has returned: what it moved. Of a tooltip, whether its item had one laid before in this UI load too.
local function Used(use, pool, heap)
  use.n = use.n + 1
  local when = use.n == 1 and 1 or use.n <= SOON and 2 or 3
  use.pool[when], use.heap[when] = use.pool[when] + pool, use.heap[when] + heap
  local link = use.laid and Tooltips.Held()
  if link then
    local sums = use.laid[link] and use.again or use.new
    sums[1], sums[2] = sums[1] + pool, sums[2] + 1
    use.laid[link] = true
  end
end

local function LeaveWithin(label)
  if onCall then
    onCall(label)
  end
  local pool = Memory.Pool()
  if pool and withinPool then
    within.pool[label] = (within.pool[label] or 0) + pool - withinPool
    within.calls[label] = (within.calls[label] or 0) + 1
    local heap = Memory.Heap()
    Account(label, pool, heap)
    if useOf[label] then
      Used(useOf[label], pool - withinPool, heap and withinHeap and heap - withinHeap or 0)
    end
  end
end

local byGrew = nil
local function Grew(a, b)
  if byGrew[a] ~= byGrew[b] then
    return byGrew[a] > byGrew[b]
  end
  return a < b
end

-- The UI load's account of the calls inside the doors, as the UI goes: the largest heap grown first.
local function SayAccount()
  local count, grew, pool = 0, 0, 0
  for label in pairs(account.calls) do
    if label ~= COLLECTOR then
      count = count + 1
      names[count] = label
      grew, pool = grew + account.grew[label], pool + account.pool[label]
    end
  end
  for i = count + 1, #names do
    names[i] = nil
  end
  byGrew = account.grew
  table.sort(names, Grew)
  local said, rest, restMb = {}, 0, 0
  for i = 1, count do
    local label = names[i]
    if i <= ACCOUNT_NAMED and account.grew[label] >= 0.005 then
      said[i] = Text.Format("%s %.2f MB (the pool %+.2f, %s calls)", label, account.grew[label],
        Mb(account.pool[label]), Text.Count(account.calls[label]))
    else
      rest, restMb = rest + 1, restMb + account.grew[label]
    end
  end
  if rest > 0 then
    said[#said + 1] = Text.Format("%s other calls %.2f MB together", Text.Count(rest), restMb)
  end
  Log.Add("mem M06", "as the UI goes, the calls made directly inside a door by the heap they grew, the garbage they " ..
    "made at the least: %s; %.2f MB in all, the pool %+.2f inside them; the collector's steps let go %.2f MB of the " ..
    "heap, and the pool moved %+.2f MB inside them", count > 0 and table.concat(said, ", ") or "none",
    grew, Mb(pool), account.freed[COLLECTOR] or 0, Mb(account.pool[COLLECTOR] or 0))
end

-- What the uses cost, the first time and at a repeat, as the UI goes.
local function SayUses()
  local said = {}
  for _, use in ipairs(USES) do
    if use.n > 0 then
      local soon, later = math.min(use.n, SOON) - 1, math.max(use.n - SOON, 0)
      local text = Text.Format("%s: the first %+.3f MB (heap %+.2f), the next %s %+.3f each (heap %+.2f), %s later %+.3f each (heap %+.2f)",
        use.name, use.pool[1], use.heap[1], Text.Count(soon), use.pool[2] / math.max(soon, 1), use.heap[2] / math.max(soon, 1),
        Text.Count(later), use.pool[3] / math.max(later, 1), use.heap[3] / math.max(later, 1))
      if use.laid then
        text = text .. Text.Format("; of these an item not laid before %+.3f each (%s), one laid before %+.3f each (%s)",
          use.new[1] / math.max(use.new[2], 1), Text.Count(use.new[2]), use.again[1] / math.max(use.again[2], 1), Text.Count(use.again[2]))
      end
      said[#said + 1] = text
    end
  end
  Log.Add("mem M07", "as the UI goes, what each use cost the pool, the first time in this UI load and at a repeat: %s",
    #said > 0 and table.concat(said, "; ") or "none used")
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
  Log.Add("mem M01", "the pool %s %.2f -> %.2f MB (%+.2f) in %.0f s, %.2f at its lowest between, %+.2f since the load " ..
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
  local rose = pool - markPool >= STEP_MB
  if rose or pool - low >= BACK_MB then
    local now = Clock.Ms()
    if not lineMs or now - lineMs >= LINE_GAP_MS then
      lineMs = now
      Line(rose and "rose" or "came back up from its lowest", pool)
    end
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
  if useOf[label] then
    Used(useOf[label], pool - atPool, Heap(atHeap) - atHeap)
  end
  if onFrame and label == FRAME then
    onFrame(ms)
  end
  if onDoor then
    onDoor(label, ms, atMs)
  end
  if markPool then
    Look(pool)
  end
end

-- The meter begins, at the add-on's load event.
local function Begin()
  local pool = Memory.Pool()
  if not pool then
    return
  end
  local heap = Heap(0)
  loadPool, loadHeap, loadMs = pool, heap, Clock.Ms()
  markPool, markHeap, markMs, low = pool, heap, loadMs, pool
  local size, given = Memory.Size()
  Log.Add("mem M01", "Guild Market %s: at the add-on's load event the pool stood at %.2f MB of %.0f (%s; work rests "
    .. "from %.0f, halts from %.0f) and the Lua heap at %.1f MB; the meter counts from here", GM.version, pool, size,
    given and "the game's size" or "named: the game gives no size", Room.TIGHT_MB, Room.LIMIT_MB, heap)
  if GM.poolAtFirst then
    Log.Add("code K02", "the pool stood at %.2f MB as the add-on's first file ran: every add-on loaded before it, its own screens' "
      .. "layouts and what earlier UI loads left", GM.poolAtFirst)
  end
  Log.Add("code K01", "the pool stood at %.2f MB as diag's first file ran (after %s of the add-on's modules, every " ..
    "layer below the features) and at %.2f MB at the add-on's load event (%+.2f: the add-on's later files, every "
    .. "later add-on's files and every add-on's saved data); the heap %.1f -> %.1f MB", filePool,
    Text.Count(fileModules), pool, pool - filePool, fileHeap or 0, heap)
end

-- The meter ends, at the load event where the support log is off: the doors' observer taken away.
local function End()
  Guard.Doors(nil, nil)
  loadPool, markPool, atPool, withinPool = nil, nil, nil, nil
  for label in pairs(within.calls) do
    within.pool[label], within.calls[label] = nil, nil
  end
  for label in pairs(account.calls) do
    account.grew[label], account.freed[label], account.pool[label], account.calls[label] = nil, nil, nil, nil
  end
end

local function Arrived(first)
  local pool = loadPool and Memory.Pool()
  if not pool then
    return
  end
  if first then
    arrivePool = pool
  end
  Log.Add("mem M01", "arrived (%s): the pool %.2f MB (%+.2f since the load event), the heap %.1f MB",
    first and "the first arrival of this UI load" or "again, after a loading screen", pool, pool - loadPool, Heap(0))
end

local function Settled()
  local pool = loadPool and Memory.Pool()
  if not pool then
    return
  end
  Log.Add("mem M01", "settled, %.0f s after arriving: the pool %.2f MB (%+.2f since arriving, %+.2f since the load " ..
    "event), the heap %.1f MB", Loop.SETTLE_MS / 1000, pool, pool - (arrivePool or pool), pool - loadPool, Heap(0))
end

local function Goes()
  local pool = loadPool and Memory.Pool()
  if not pool then
    return
  end
  Line("as the UI goes", pool)
  local text, inPool, inHeap, inMs, inCalls = Doors(session, SESSION_NAMED)
  local heap = Heap(loadHeap)
  Log.Add("mem M01", "the UI goes: since the load event the pool %.2f -> %.2f MB (%+.2f) in %.0f s over %s lines, the " ..
    "heap %.1f -> %.1f MB; inside the add-on's doors %+.2f MB (heap %+.1f) in %s entries of %.1f s: %s; outside " ..
    "them %+.2f MB (heap %+.1f)", loadPool, pool, Mb(pool - loadPool), (Clock.Ms() - loadMs) / 1000,
    Text.Count(lines), loadHeap, heap, Mb(inPool), HeapMb(inHeap), Text.Count(inCalls), inMs / 1000, text,
    Mb(pool - loadPool - inPool), HeapMb(heap - loadHeap - inHeap))
  SayAccount()
  SayUses()
end

if filePool then
  Guard.Doors(Enter, Leave, EnterWithin, LeaveWithin)
  Signal.On(Loop.LOADED, function()
    if Log.On() then
      Begin()
    else
      End()
    end
  end)
  Signal.On(Loop.ARRIVED, Arrived)
  Loop.Settled("the meter", Settled)
  Signal.On(Loop.GOES, Goes)
end

function Meter.Hear(frame, call)
  onFrame, onCall = frame, call
end

function Meter.Doors(door)
  onDoor = door
end

GM.Meter = Meter
