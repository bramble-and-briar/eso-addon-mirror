-- Index: when an item's record (engine/IndexRecords) is made anew. One rule says it, Index.Due, of the item's own record
-- alone; there is no judgement of the records as a whole.
--
--   Index.Due(item, now) -> why or nil   why the record is to be made anew, a place in WHY: it was never made; a fact of
--                          the item moved since; another recipe stands; a listing of it ended; it was made a day ago or
--                          more. What ages in a record until then, on purpose: how much its traders sell, their ranks
--                          but for a far move (engine/IndexReach), the hours they were watched, the medians all items
--                          share, a district at the weekly change, the age of every listing. The order of a list may
--                          so miss a row for a day; a figure shown never rests on a record (Figures.Rests)
--   Index.Touch(item)      a fact of the item moved ("item touched"): its record is marked, and once the Market was needed
--                          in this UI load it is made anew in the next frames (rank FRESH)
--   Index.Need()           a list ordered by the records is wanted (a Market reading). The first need of a UI load, and
--                          the first after each clock hour, a new recipe or a move that reaches items, asks for a round: one
--                          look at every record, each that is due made anew (rank BACKGROUND). Nothing else begins one:
--                          a UI load makes no item, and nothing is priced in a session he never shops in (James,
--                          2026-12-09)
--   Index.Working()        a round is asked for or under way
--   Index.Check()          a moved setting or outside table is a new recipe where the words of the recipe are others by it;
--                          a new outside table, or a moved traders' table, may reach items (engine/IndexReach). Every
--                          making checks first, so a record never carries a recipe it was not made by
--   Index.Made()           how many makings since the add-on loaded
--   Index.Cost(item) -> ms what making the item is expected to take, by its facts (engine/IndexRate): the one estimate
--   Index.Goes()           as the UI goes (features/wiring): the records made since they were last saved are saved
--   Index.Reset(now)       as at a UI load with nothing kept (for the tests)
--
-- THE RECIPE'S WORDS: the saved form, the pricing code (IndexCode.DIGEST, which tools/manifest moves), the settings the
-- rules read, since when the outside table's copies each say what moved from the one before (facts/Outside: a table whose
-- moves are known is no new recipe, and only the items of the ids that moved are marked), and when the sale rates this UI
-- load prices with were measured. Those rates are measured anew once a week, so every item is priced anew once a week.
--
-- The signals: "index begun" as a round is added, "index settled" as it ends with every item looked at.
--
-- THE BAR says how many of all the items have a record that stands. A round counts those due before it makes any, so one
-- begun again (a page closed, a UI load, a trader's far move) shows what the ones before it made, and says nothing
-- until it has counted (James, 2026-12-22: "It usually seemed like it started from the beginning again").
--
-- Two jobs, one queue and one cursor: what an event touched, in the order it was touched, and the round's next item.
-- Before either, the items a new outside table or a trader's far move reaches are marked (engine/IndexReach). A round reads
-- the saved records back first.
-- In a light place (Work's LIGHT: the world, a menu of the game's) an item too long for the frame is left as it is, due,
-- and the next trader's screen or screen of the add-on's begins a round for what was left.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Work = GM.Work
local Collector = GM.Collector
local Saved = GM.Saved
local Settings = GM.Settings
local Outside = GM.Outside
local Items = GM.Items
local Listings = GM.Listings
local Sales = GM.Sales
local Goings = GM.Goings
local Reads = GM.Reads
local Forget = GM.Forget
local TraderTable = GM.TraderTable
local Figures = GM.Figures
local SaleRates = GM.SaleRates
local Records = GM.IndexRecords
local Reach = GM.IndexReach
local IndexRate = GM.IndexRate
local IndexCode = GM.IndexCode

local Index = {}

local OLD_H = 24
local NEVER, MOVED, RECIPE, ENDED, OLD = 1, 2, 3, 4, 5
local WHY = { "never made", "whose facts, trader or outside figure moved", "of another recipe", "with a listing ended", "a day old" }
local BASE = 8                -- the units of what any making costs, beside its facts
local LABEL = "Deriving prices"
local COUNTED = 200           -- the records a piece of the count before a round looks at
local SAY_FROM = 100          -- a line is written once this many items were made anew since the last

local floor = math.floor
local EPOCH = Saved.EPOCH

Signal.Declare("index settled")
Signal.Declare("index begun")

local seenSettings, seenOutside, seenTable = -1, -1, -1
local made = 0                              -- makings since the add-on loaded
local queue = { head = 1, tail = 0 }        -- the touched items, read from `head`
-- The round: the next item, how many are left, whether one is asked for, the hour the last began, whether the Market was
-- needed in this UI load, and how many items were left for want of a long frame.
local roundAt, roundLeft, asked, roundHour, needed, skipped = 1, 0, false, -1, false, 0
local countAt, due = 0, 0                   -- the count before a round: the last item looked at; how many are due
local roundOf = 0                           -- the items there were as the round began: those that come since are touched
local far = false                           -- the items a new outside table or a trader's far move reaches are still to be marked
local touchedJob, roundJob
-- Since the last line: makings by why, those a page or a tooltip asked for, the items left, the rounds ended.
local why, others, left, rounds = { 0, 0, 0, 0, 0 }, 0, 0, 0
local making = false                        -- a job's making is under way (else it is one asked for)

function Index.Made()
  return made
end

function Index.Due(item, now)
  local isMade, moved, recipe, hour, ends = Records.Proof(item)
  if not isMade then
    return NEVER
  elseif moved then
    return MOVED
  elseif recipe ~= Records.Standing() then
    return RECIPE
  elseif ends and not Listings.Stands(ends, now) then
    return ENDED
  elseif (floor((now - EPOCH) / 3600) - hour) % Records.HOURS >= OLD_H then
    return OLD
  end
  return nil
end

local words = {}
local function Words()
  local copy = Saved.World() and Saved.World().outside
  words[1], words[2] = string.format("%.0f", Records.FORM), IndexCode.DIGEST
  words[3] = string.format("%.0f", copy and (copy.since or copy.at) or 0)
  words[4] = string.format("%.0f", SaleRates.Since())
  for i = 1, #Figures.SETTINGS do
    words[4 + i] = tostring(Settings.Get(Figures.SETTINGS[i]))
  end
  return table.concat(words, " ")
end

function Index.Check()
  if Settings.Version() ~= seenSettings or Outside.Version() ~= seenOutside then
    seenSettings, seenOutside = Settings.Version(), Outside.Version()
    seenTable = -1                          -- (a new outside table reaches items, and with another recipe every record may
    if Records.Recipe(Words()) then         -- have gone, its traders' standings with it: what waits is looked at again)
      countAt, due = 0, 0
      asked = needed or asked
    end
  end
  if needed and TraderTable.Version() ~= seenTable then
    seenTable = TraderTable.Version()
    far = far or Reach.Waits()
    asked = asked or far
  end
end

local function AddJobs()
  if (far or queue.tail >= queue.head) and (not touchedJob.life or touchedJob.life.ended) then
    Work.Add(touchedJob)
  end
  if (asked or roundLeft > 0) and (not roundJob.life or roundJob.life.ended) then
    roundJob.label, roundJob.progress = nil, nil
    Work.Add(roundJob)
    Signal.Emit("index begun", true)
  end
end

function Index.Touch(item)
  Records.Moved(item)
  if needed and Records.Queue(item, true) then
    queue.tail = queue.tail + 1
    queue[queue.tail] = item
  end
  AddJobs()
end

function Index.Need()
  local now = Clock.Seconds()
  TraderTable.At(now)
  needed = true
  Index.Check()
  asked = asked or floor(now / 3600) ~= roundHour
  AddJobs()
end

function Index.Working()
  return asked or roundLeft > 0
end

-- The size of an item's making in units: BASE and its facts at its last making; for one never made, those counted now.
local function Units(item)
  local class = Records.Class(item)
  return BASE + (class and 2 ^ class or Listings.Open(item) + Sales.Open(item) + Sales.OpenSums(item) + Goings.Open(item))
end

function Index.Cost(item)
  return IndexRate.Ms(Units(item))
end

-- The making that took longest since the UI load, in words; nothing with none timed.
local function Dearest()
  local item, ms, steps, longest, listings, sales, goings, copies = Figures.Dearest()
  if item == 0 then
    return ""
  end
  return string.format("; the dearest to price in this UI load: %s, %.0f ms in %.0f step(s), the longest %.0f ms, of %.0f "
    .. "listing(s), %.0f sale(s) and %.0f gone, these weighed against %.0f copies", Items.Name(item) or "an item with no name",
    ms, steps, longest, listings, sales, goings, copies)
end

-- What the items were made anew for since the last such line, once they are SAY_FROM (`always`: were there any, or a round
-- that made none), and how things stand.
local function Say(how, always)
  local count = others
  for k = 1, #why do
    count = count + why[k]
  end
  if count < SAY_FROM and not (always and count + rounds > 0) then
    return
  end
  local parts = {}
  for k = 1, #why do
    parts[k], why[k] = string.format("%.0f %s", why[k], WHY[k]), 0
  end
  Log.Add("engine N01", "index: %s: %.0f making(s) since the last such line, of %.0f item(s): %s, %.0f as a page or a tooltip "
    .. "asked; %.0f left for a trader's screen or the add-on's; %.0f round(s) ended, %s%s", how, count, Items.Count(),
    table.concat(parts, ", "), others, left, rounds, Index.Working()
      and string.format("one under way (%.0f to look at)", asked and Items.Count() or roundLeft) or "none under way",
    Dearest())
  others, left, rounds = 0, 0, 0
end

-- Every making keeps its record, whoever asked for it.
Figures.Hear(function(item, F)
  Index.Check()
  Records.Put(item, F)
  made, others = made + 1, others + (making and 0 or 1)
  if asked or far then
    AddJobs()                               -- (the check above may have found items to mark, or another recipe)
  end
end)

-- A job's next piece: the item `job.next` gives, weighed; one too long for where he is stays due. Judged at each weighing:
-- one weighed at a trader's screen and left for the next frame is judged again where he is then.
local function Weigh(job)
  local item = job.pending
  if not item then
    item, job.why = job.next()
    job.units, job.took = item and Units(item), 0
  end
  if item and not Work.Fits(IndexRate.Ms(job.units)) then
    item, job.midway, skipped, left = nil, false, skipped + 1, left + 1
  end
  job.pending = item
  return item and job.units or 1
end

-- The piece its weighing found, made or made on until the deadline (Figures.Of; it then stays the job's next piece, and is
-- weighed again); true where there was one (else it was a piece of looking).
local function Make(job, deadline)
  local item, before, began = job.pending, made, Clock.Ms()
  job.pending = nil
  if not item then
    return false
  end
  making = true
  local F = Figures.Of(item, Clock.Seconds(), deadline)
  making, job.midway = false, F == nil
  if not F then
    job.took = job.took + Clock.Ms() - began
    job.pending = item
    return true
  end
  why[job.why] = why[job.why] + 1
  if made == before then
    Records.Put(item, F)                    -- (answered from what was just made: the record had been marked meanwhile)
    made = made + 1
  end
  IndexRate.Took(job.units, job.took + Clock.Ms() - began)
  return true
end

-- One piece of marking the items a move reaches; true where none is left. Both jobs do it before any item of theirs, so an
-- item touched and reached is made once, and none is judged before its mark.
local function Marked()
  if far and Reach.Step() then
    far = false
    Log.Add("engine N06", "index: %s", Reach.Tell())
  end
  return not far
end

-- (No label: it follows a scan or the guilds' history, which the bar names.)
touchedJob = { name = "index: items an event touched", rank = Work.FRESH, weigh = Weigh }
function touchedJob.next()
  if not Marked() then
    return nil
  end
  while queue.head <= queue.tail do
    local item = queue[queue.head]
    queue.head = queue.head + 1
    Records.Queue(item, false)
    local reason = Index.Due(item, Clock.Seconds())
    if reason then
      return item, reason
    end
  end
  return nil
end
function touchedJob.each(job, deadline)
  if Make(job, deadline) or far or queue.head <= queue.tail then
    return false
  end
  queue.head, queue.tail = 1, 0
  if not Reads.Open() then
    Say("what events touched is made")
  end
  return true
end

-- One piece of counting the items due; true once all are counted.
local function Counted()
  local now, last = Clock.Seconds(), math.min(countAt + COUNTED, Items.Count())
  for item = countAt + 1, last do
    due = due + (Index.Due(item, now) and 1 or 0)
  end
  countAt = last
  return last == Items.Count()
end

roundJob = { name = "index: stale items", rank = Work.BACKGROUND, weigh = Weigh }
function roundJob.next()
  if asked then
    if not Records.Read(0) or not Marked() or not Counted() then
      return nil                            -- (a piece of one of them)
    end
    roundJob.label, roundJob.due = LABEL, due
    countAt, due, asked, skipped, roundLeft, roundHour = 0, 0, false, 0, Items.Count(), floor(Clock.Seconds() / 3600)
    roundAt, roundOf = roundAt <= roundLeft and roundAt or 1, roundLeft
  end
  if roundLeft <= 0 then
    return nil
  end
  local item = roundAt
  roundAt, roundLeft = roundAt % roundOf + 1, roundLeft - 1
  local reason = Index.Due(item, Clock.Seconds())
  if reason then
    return item, reason
  end
  return nil
end
function roundJob.each(job, deadline)
  if Make(job, deadline) then
    job.due = math.max(job.due - (job.midway and 0 or 1), 0)
  end
  job.progress = job.label and 1 - math.min(job.due, roundLeft) / math.max(Items.Count(), 1)
  if asked or roundLeft > 0 or job.midway then
    return false
  end
  rounds = rounds + 1
  Say(string.format("a round ended %.1f s after it was asked for", (Clock.Ms() - job.life.addedMs) / 1000))
  Signal.Emit("index settled")
  return true
end

function Index.Goes()
  Say("the UI goes", true)
  local before = Collector.Heap()
  local records, texts, all = Records.Write()
  local after = Collector.Heap()
  if records > 0 then
    Log.Add("engine N05", "index: as the UI goes, %.0f record(s) made since they were last saved are saved in %.0f text(s), %s; the "
      .. "heap %+.0f KB by it", records, texts, all and "every record written anew" or "beside those saved before",
      before and after and (after - before) * 1024 or 0)
  end
end

function Index.Reset(now)
  Records.Reset()
  countAt, due, queue.head, queue.tail, roundLeft, asked, far, needed, roundHour, skipped = 0, 0, 1, 0, 0, false, false, false, -1, 0
  touchedJob.pending, roundJob.pending, others, left, rounds = nil, nil, 0, 0, 0
  for k = 1, #why do
    why[k] = 0
  end
  seenTable = -1
  IndexRate.Reset()
  TraderTable.At(now)
  Index.Check()
end

Signal.On("item touched", Index.Touch)
Signal.On("item folded", function(from, into)
  Index.Touch(from)
  Index.Touch(into)
end)
Signal.On("read ended", function()
  Index.Check()
  AddJobs()
end)
Signal.On(Forget.EMPTIED, function()
  asked, seenTable = needed, -1             -- (every record went: a round finds what is left to price)
  AddJobs()
end)
Signal.On(Work.DOING, function(what)
  if what == Work.TRADING and skipped > 0 then
    asked = true
    AddJobs()
  end
end)

GM.Index = Index
