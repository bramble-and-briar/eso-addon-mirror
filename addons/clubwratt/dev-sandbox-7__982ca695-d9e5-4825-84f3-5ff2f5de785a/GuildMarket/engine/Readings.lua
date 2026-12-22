-- Readings: the Market's reading, and how any reading is started and cancelled.
--
-- A reading answers a screen: "the first so many items by this sort under these filters", and on the screen's ask
-- the next so many (Readings.More). It is a job of rank SCREEN whose rows the caller takes through a `Rows` holder
-- (engine/Rows.lua states the holder and the taker).
--
--   Readings.Market(caller, spec, changed, quiet) -> R
--       caller    any value that names who asks (a view): its reading still under way is cancelled, and its
--                 holder R is the same table at every ask, so the rows of the last reading stand until the next
--       spec      sort        conf, count, age, lo, margin, return, sales, seen (sales where none is named) or
--                             name: by the item's name (engine/NameOrder), an item with no name last either way
--                 down        true: the greatest first, Z to A by name (true where nil)
--                 limit       rows wanted (300 where none is named)
--                 first       rows of the first screen (12): told as soon as they stand
--                 ticks       a list of any of "deals", "fast", "scalp": a row passes every one named
--                 seenWithin  seconds: only what was last seen standing that lately
--                 fresh       true: only an item whose listing that stands for it is likely still there at the
--                             reading's clock (engine/Relevance's Relevant: Still.There)
--                 categories  a list of names of Figures.CATEGORIES: only those (an empty list: none)
--                 filed       a table by facts/Answers' filing code, true for each taken: only items a trader's
--                             Browse tab files so (Figures' `filed`); an item whose filing was never asked, or that
--                             the game's own test files nowhere (Answers.NOWHERE: every consumable, whose test
--                             takes nothing, tradinghousecategories_shared.lua:677-688; a tabard, which has none),
--                             is held to `categories` instead, as the nearest the facts can say
--                 takes       takes(item, F): false leaves out an item whose figures the rest passed (a trader's
--                             search's quality, level and price, features/market): asked of a candidate's record
--                             alone, never in the pass
--                 words       text: only items whose names hold every word (Names.Match)
--                 bare        a number: the pass also lists, in R.bare[1..R.bareCount], up to so many items that
--                             pass the ticks, the time and the words and whose category the game was never
--                             asked (whatever the categories named), or, with `filed`, whose filing was never
--                             asked: what a screen may ask about
--       changed   the taker, changed(R, from, to) (Rows)
--       quiet     true: the reading's job has no label, so it never takes the bar (a place read again behind the
--                 rows it shows; James, 2026-12-17: "it kind of flashes and overwrites the blue bar temporarily for
--                 like a split second and happens every 2 seconds")
--     R's columns, by slot: item, kind, level, quality, each, stack, total, trader, ends, seller (the listing that
--     stands for the item: its kind, level and quality, price for one, stack, price, trader number, end and
--     seller's place), price, conf, how (the Fair Price of that level), margin, percent, deal, why, frame, tier,
--     wait, fast, scalp, count, units, traders, lowEach, lowTrader, put, seenAt, soonest, seen, known, outside,
--     outsideFits: each the field of that name of Figures' record, copied as the row was made.
--     R.now       the clock of the ask: what the cells' ages and colours, and the filters by time, read
--     R.unmade    how many items the pass met that were never made or marked by an event and that this reading
--                 did not take: above 0 the rows are true and the order may be short of items; the index is
--                 asked to make them and says "index settled" when it has
--     R.hinted    how many items the pass met whose numbers are hints (kept from before the UI load and not
--                 trusted, or made under versions that moved since): ordered by those numbers like any, and
--                 made anew by the index, which says "index settled" when it has
--     R.matched   how many items passed the filters by their codes: the whole match, whatever the limit
--     R.passes    how many times the index was passed
--     R.made      how many items the reading's steps priced (Figures.Of), its steps on included (Readings.More)
--     R.failed    true where a step of the reading threw: the taker is told once more, R.pending false, and the
--                 rows made before the throw stand
--   Readings.Cancel(caller)       ends the caller's reading, if one is under way; its taker hears no more
--   Readings.Replace(caller, item) -> position or nothing
--                                 places one item again in the caller's Market reading, under way or ended,
--                                 without reading the ask again: its figures are made anew (Figures.Of, now);
--                                 its row moves to the place they give it, or is dropped where it no longer
--                                 passes the ask's filters and words, or comes in where it had none and now
--                                 passes (the row past the limit waits as a spare, below). The taker is told the positions
--                                 that changed. Returns the item's position; nothing where it has no row. A
--                                 reading still under way makes no second row of it. No garbage once warm
--   Readings.More(caller, limit) -> true or false
--                                 the caller's Market reading, ended, goes on to `limit` rows: the rows standing
--                                 stay as they are, with their figures, and the next ones by the sort come after
--                                 them (the taker is told them as any reading's), as a reading of that limit would
--                                 take them: the spares first, then a pass for the candidates beyond the last one
--                                 taken, so as many candidates are made in all as a reading of `limit` makes
--                                 (limit + SLACK). False, with nothing begun, where no more can come: the limit is
--                                 not above the reading's, or the match is passed whole and no spare waits
--   Readings.Begin(caller, job)   for the other readings of the engine: cancels the caller's reading and adds `job`
--   Readings.Matcher(spec [, M]) -> M   one item at a time held to a Market spec's filters and words (its sort,
--                                 limit, first and bare aside): a mark a page draws (features/market's saved
--                                 searches). M is filled again where it is handed back; the words' items are not
--                                 walked, so an item met after it was made is held to them all the same
--   Readings.Matches(M, item, now) -> taken, unfiled   whether a reading of that spec would take the item, by its
--                                 figures made now (Figures.Of). Its name and its category are held first, from the
--                                 name and the kept answers alone, so an item they leave out is never made.
--                                 unfiled: true where its name passed, the spec files by a trader's Browse tab
--                                 (`filed`) and the item's filing was never asked: held to `categories` meanwhile, as
--                                 a reading holds it, and worth asking about (the reading's `bare`)
--
-- The three steps (docs/ARCHITECTURE.md, section 5), after the numbers kept from before the UI load are read back
-- (IndexKept.Read: the first reading of a UI load, a few steps) and, for a reading by name, the names ranked
-- (NameOrder.Make: the first such reading of a UI load ranks every item, a later one only where items came since).
-- By name the code is the item's rank, which is the figure itself: a row is ordered by it, and an item named since
-- the ranks were made takes its rank as its row is made (NameOrder.Place; Readings.Replace too):
--   1. One pass of the index: numbers only. The limit + SLACK best by the sort's code are kept (a heap, the
--      lesser item number first among equal codes), and up to STALE_MOST items never made or marked beside them
--      (an item whose numbers are hints competes by them, and is counted in R.hinted).
--   2. The candidates are made with Figures.Of in the order of their codes; one that no longer passes is dropped;
--      each row is put at the place its true figure gives it (so a row whose figure moved it is re-placed), and
--      the first screen is told as soon as it stands, while R.pending says the order is not final.
--   3. Where fewer rows than the limit stand and the pass left items out, or where the worst code taken is a step
--      of a scale (Index.Exact says no) shared by a row that stands and by items left out, the pass runs again
--      for the next candidates, PASSES times at the most.
-- A row made that falls past the limit is kept as a SPARE (its slot holds its figures): Readings.More puts the
-- spares in first, and Readings.Replace finds an item among them, so no item has two rows.
-- A stale code can cost a row its place for one reading. It cannot show a wrong figure: every figure of a row is
-- Figures.Of's, made in this reading.
local GM = GuildMarket
local Clock = GM.Clock
local Pages = GM.Pages
local Work = GM.Work
local Saved = GM.Saved
local Items = GM.Items
local Names = GM.Names
local Figures = GM.Figures
local Index = GM.Index
local IndexKept = GM.IndexKept
local NameOrder = GM.NameOrder
local Rows = GM.Rows
local Relevance = GM.Relevance

local Readings = {}

local SLACK = 64          -- candidates taken beyond the limit
local STALE_MOST = 64     -- stale or never-made items a reading takes
local PASSES = 4          -- the most passes of one reading: so many times limit + SLACK candidates at the most
local EPOCH_AT, MINUTES, BARE_AT = 2 ^ 46, 2 ^ 22, Index.BARE_AT
local RANKS = 2 ^ 52      -- past every rank: an item with none is ordered as this, last either way
-- The sort by name beside Index.SORTS: page 4 is NameOrder's ranks, a greater rank further on A to Z, so "down"
-- is Z to A. A rank can be a fraction (one placed half way): the code holds it to 1/256.
local NAME = { page = 4, div = 2 ^ -8, mod = RANKS, flip = false, unit = RANKS, center = 0, exactTo = RANKS }
local NONE = {}           -- the page of ranks past their end: no item there has a rank yet

local COLUMNS = { "item", "kind", "level", "quality", "each", "stack", "total", "trader", "ends", "seller", "price", "conf",
  "how", "margin", "percent", "deal", "why", "frame", "tier", "wait", "fast", "scalp", "count", "units", "traders",
  "lowEach", "lowTrader", "put", "seenAt", "soonest", "seen", "known", "outside", "outsideFits", "key" }
local TICKS = { deals = "deal", fast = "fast", scalp = "scalp" }
local FRESH = { relevant = true }   -- the Seen filter's Fresh: Relevance's Relevant alone

local floor = math.floor
local jobOf = {}          -- caller -> the job of its reading
local held = {}           -- caller -> its Market reading's state
local CODE, SLOT = GM.Categories.CODE, GM.Categories.SLOT
local NOWHERE = GM.Answers.NOWHERE

function Readings.Cancel(caller)
  local job = jobOf[caller]
  if job and job.life and not job.life.ended then
    Work.Cancel(job)
  end
end

function Readings.Begin(caller, job)
  Readings.Cancel(caller)
  jobOf[caller] = job
  Work.Add(job)
end

-- The heap of one pass: M.hKey and M.hItem at 1..M.size, the worst candidate at 1.
local function Worse(keyA, itemA, keyB, itemB)
  return keyA < keyB or (keyA == keyB and itemA > itemB)
end

local function Down(hKey, hItem, at, size)
  local key, item = hKey[at], hItem[at]
  while true do
    local child = at * 2
    if child > size then
      break
    end
    if child < size and Worse(hKey[child + 1], hItem[child + 1], hKey[child], hItem[child]) then
      child = child + 1
    end
    if not Worse(hKey[child], hItem[child], key, item) then
      break
    end
    hKey[at], hItem[at] = hKey[child], hItem[child]
    at = child
  end
  hKey[at], hItem[at] = key, item
end

local function Push(M, key, item)
  local hKey, hItem = M.hKey, M.hItem
  if M.size < M.room then
    local at = M.size + 1
    M.size = at
    while at > 1 do
      local parent = floor(at / 2)
      if not Worse(key, item, hKey[parent], hItem[parent]) then
        break
      end
      hKey[at], hItem[at] = hKey[parent], hItem[parent]
      at = parent
    end
    hKey[at], hItem[at] = key, item
  else
    hKey[1], hItem[1] = key, item
    Down(hKey, hItem, 1, M.size)
  end
end

local function Stale(M, item)
  if M.staleCount < STALE_MOST then
    M.staleCount = M.staleCount + 1
    M.stale[M.staleCount] = item
  else
    M.R.unmade = M.R.unmade + 1
  end
end

-- One stretch of the pass: `n` items whose three numbers lie at 1..n of the arrays; item i is items[i], or
-- first + i where no list is given. From M.passI on, looking at the clock after each item: true once the stretch is
-- passed, false where the deadline came first (M.passI is then the next item's place).
local function PassOver(M, page1, page2, page3, n, first, items, deadline, page4, filing)
  local ok, catOk, seenFrom, epoch, trusted, fileOk = M.ok, M.slotOk, M.seenFrom, M.epoch, M.trusted, M.fileOk
  local codes = M.page == 1 and page1 or M.page == 2 and page2 or M.page == 3 and page3 or page4
  local div, mod, turned = M.div, M.mod, M.turned
  local boundKey, boundItem, hKey, hItem = M.boundKey, M.boundItem, M.hKey, M.hItem
  local firstPass = M.passes == 0
  local R, bareLeft = M.R, firstPass and M.bareMost - M.R.bareCount or 0
  for i = M.passI, n do
    local n1 = page1[i]
    local flags = n1 % 256
    local item = items and items[i] or first + i
    local filed = fileOk and filing and filing[i] or 0       -- (the filing + 1; 1 never asked)
    if fileOk and filed == 0 and ok[flags] then
      filed = Index.Filed(item)                               -- (its numbers are from before the UI load)
    end
    if bareLeft > 0 and (n1 >= BARE_AT or fileOk and filed == 1) and ok[flags]
        and (seenFrom == 0 or page3[i] % MINUTES >= seenFrom) then
      bareLeft, R.bareCount = bareLeft - 1, R.bareCount + 1
      R.bare[R.bareCount] = item
    end
    if firstPass then
      local e = floor(page2[i] / EPOCH_AT)
      if flags % 4 >= 2 or flags % 2 == 0 then
        Stale(M, item)
      elseif e ~= epoch and e ~= trusted then
        R.hinted = R.hinted + 1
      end
    end
    local placed
    if filed > 1 and filed <= NOWHERE then         -- (NOWHERE + 1, filed nowhere: by its category)
      placed = fileOk[filed - 1] == true
    else
      placed = not catOk or catOk[floor(n1 / 256) % 16]
    end
    if ok[flags] and placed and (seenFrom == 0 or page3[i] % MINUTES >= seenFrom) then
      local key = floor((codes[i] or 0) / div) % mod
      if turned then
        key = mod - 1 - key
      end
      if page4 and (codes[i] or 0) == 0 then
        key = -1                -- (no name, or no rank yet: after every name, either way)
      end
      if not boundKey or key < boundKey or (key == boundKey and item > boundItem) then
        M.matched = M.matched + 1
        if M.size < M.room or Worse(hKey[1], hItem[1], key, item) then
          Push(M, key, item)
        end
      end
    end
    if Clock.Ms() >= deadline then
      M.passI = i + 1
      return false
    end
  end
  M.passI = 1
  return true
end

-- Step 1: one pass of the index (or of the items the words match), to the deadline: true once every item is
-- passed, the candidates then in order, the best first; false where the deadline came first (M.passP and M.passI
-- say where it goes on). M.passP is nil while no pass is under way.
local function Pass(M, deadline)
  if not M.passP then
    M.passP, M.passI, M.size, M.matched = 1, 1, 0, 0
    -- (a pass takes limit + SLACK candidates; one after Readings.More only those a reading of its limit would
    -- have taken beyond the candidates made before it)
    M.room = M.taken < M.limit + SLACK and M.limit + SLACK - M.taken or M.limit + SLACK
    M.epoch, M.trusted = Index.Epoch()
    if M.words then
      local w1, w2, w3, w4, w5 = M.w1, M.w2, M.w3, M.w4, M.w5
      local _, _, _, P4 = Index.Pages()
      for i = 1, M.wordCount do
        w1[i], w2[i], w3[i] = Index.Get(M.wordItems[i])
        w4[i] = M.page == 4 and NameOrder.Rank(M.wordItems[i]) or 0
        w5[i] = Pages.Get(P4, M.wordItems[i]) or 0
      end
    end
  end
  local P1, P2, P3, P4 = Index.Pages()
  if M.words then
    if not PassOver(M, M.w1, M.w2, M.w3, M.wordCount, 0, M.wordItems, deadline, M.page == 4 and M.w4, M.w5) then
      return false
    end
  else
    while M.passP <= Pages.PageCount(P1) do
      local p = M.passP
      local page1, n = Pages.Page(P1, p)
      local page4 = M.page == 4 and (Pages.Page(NameOrder.Pages(), p) or NONE)
      local filing = M.fileOk and (Pages.Page(P4, p) or NONE)
      if not PassOver(M, page1, Pages.Page(P2, p), Pages.Page(P3, p), n, (p - 1) * Pages.SIZE, nil, deadline, page4,
          filing) then
        return false
      end
      M.passP = p + 1
    end
    if M.passes == 0 then
      -- The items past the arrays' end were never made: some are taken, the rest counted.
      local from, to = Pages.Count(P1) + 1, Items.Count()
      local take = to - from + 1 < STALE_MOST - M.staleCount and to - from + 1 or STALE_MOST - M.staleCount
      for item = from, from + take - 1 do
        Stale(M, item)
      end
      if to - from + 1 > take then
        M.R.unmade = M.R.unmade + to - from + 1 - take
      end
    end
  end
  M.passP = nil
  local hKey, hItem = M.hKey, M.hItem
  for size = M.size, 2, -1 do
    hKey[1], hKey[size], hItem[1], hItem[size] = hKey[size], hKey[1], hItem[size], hItem[1]
    Down(hKey, hItem, 1, size - 1)
  end
  M.left = M.matched - M.size
  M.taken, M.passes, M.at = M.taken + M.size, M.passes + 1, 1
  -- (the first pass counts every item that passes; a later one only those past it)
  M.R.passes, M.R.matched = M.passes, M.passes == 1 and M.matched or M.R.matched
  if M.size > 0 then
    M.boundKey, M.boundItem = hKey[M.size], hItem[M.size]
  end
  return true
end

-- Whether the item's category passes: its filing where it was asked, a filing is asked for and the game files it
-- somewhere, else its category.
local function Placed(M, F)
  if M.fileOk and F.filed > 0 and F.filed ~= NOWHERE then
    return M.fileOk[F.filed] == true
  end
  return not M.catOk or M.catOk[F.category] == true
end

local function Passes(M, F, item)
  return F.has == 1 and (not M.deal or F.deal == 1) and (not M.fast or F.fast == 1) and (not M.scalp or F.scalp == 1)
    and (M.seenAfter == 0 or F.seenAt >= M.seenAfter) and Placed(M, F)
    and (not M.fresh or Relevance.Listing(M.fresh, F.put, F.seenAt, M.R.now, F.repTrader, false))
    and (not M.takes or M.takes(item, F) == true)
end

local function ValueOf(sort, F)
  if sort == "sales" then
    return F.sortSales
  elseif sort == "conf" then
    return F.conf
  elseif sort == "count" then
    return F.count
  elseif sort == "age" then
    return -F.put
  elseif sort == "lo" then
    return F.repEach
  elseif sort == "margin" then
    return F.margin
  elseif sort == "return" then
    return F.percent
  end
  return F.seenAt
end

-- The value a row is ordered by: by name its rank (the level, then the item, for one name), else the figure.
local function Value(M, F, item)
  if M.page ~= 4 then
    return ValueOf(M.sort, F), item
  end
  local r = NameOrder.Place(item)       -- (an item named since the ranks were made takes its rank now)
  return r > 0 and r or M.R.down and -RANKS or RANKS, F.level * 2 ^ 24 + item
end

-- Copies one item's figures into its row's slot.
local function Fill(M, slot, F, item, key)
  local R = M.R
  R.sort[slot], R.tie[slot] = Value(M, F, item)
  R.key[slot], R.item[slot] = key, item
  R.kind[slot], R.level[slot], R.quality[slot], R.each[slot] = F.repKind, F.level, F.quality, F.repEach
  R.stack[slot], R.total[slot], R.trader[slot], R.ends[slot] = F.repStack, F.repTotal, F.repTrader, F.repEnds
  R.seller[slot], R.price[slot], R.conf[slot], R.how[slot] = F.repSeller, F.price, F.conf, F.how
  R.margin[slot], R.percent[slot], R.deal[slot], R.why[slot] = F.margin, F.percent, F.deal, F.why
  R.frame[slot], R.tier[slot], R.wait[slot], R.fast[slot] = F.frame, F.tier, F.wait, F.fast
  R.scalp[slot], R.count[slot], R.units[slot], R.traders[slot] = F.scalp, F.count, F.units, F.traders
  R.lowEach[slot], R.lowTrader[slot], R.put[slot], R.seenAt[slot] = F.lowEach, F.lowTrader, F.put, F.seenAt
  R.soonest[slot], R.seen[slot], R.known[slot] = F.soonest, F.seen, F.known
  R.outside[slot], R.outsideFits[slot] = F.outside, F.outsideFits
end

-- Puts a made row at its place; the row then past the limit waits as a spare.
local function Place(M, slot)
  local R = M.R
  Rows.Place(R, slot)
  if R.n > M.limit then
    M.spareCount = M.spareCount + 1
    M.spare[M.spareCount] = R.order[R.n]
    R.n = R.n - 1
  end
end

-- Every spare placed again: those within the limit become rows (a row gone, the limit raised), the rest wait.
local function Spares(M)
  local spare, count = M.spare, M.spareCount
  M.spare, M.spareTo, M.spareCount = M.spareTo, spare, 0
  for i = 1, count do
    Place(M, spare[i])
  end
end

-- Makes one candidate's figures and, where it passes, its row.
local function Row(M, item, key, now)
  if M.doneRun[item] == M.run then
    return
  end
  M.doneRun[item] = M.run
  M.R.made = M.R.made + 1
  local F = Figures.Of(item, now)
  if not Passes(M, F, item) then
    return
  end
  local slot = Rows.Slot(M.R)
  Fill(M, slot, F, item, key)
  Place(M, slot)
end

-- Step 3's question: whether the next candidates by code could still belong among the rows.
local function WantsMore(M)
  local R = M.R
  if M.left <= 0 or M.size == 0 or M.passes >= M.most then
    return false
  end
  if R.n < M.limit or M.taken < M.limit + SLACK then
    return true
  end
  if Index.Exact(M.code, M.turned and M.mod - 1 - M.boundKey or M.boundKey) then
    return false
  end
  for position = 1, R.n do
    if R.key[R.order[position]] == M.boundKey then
      return true
    end
  end
  return false
end

-- The reading's steps: each piece (an item passed, a candidate made) is followed by a look at the clock, so a step
-- ends within one piece of its deadline.
local function Step(job, deadline)
  local M = job.reading
  local R = M.R
  local now = Clock.Seconds()
  if M.passes == 0 and not M.passP then
    -- (A UI load's first reading reads back the numbers kept from before it, then passes them; by name, the
    -- names are ranked first.)
    if not IndexKept.Read(deadline) or M.page == 4 and not NameOrder.Make(deadline) then
      return false
    end
    if not Pass(M, deadline) then
      return false
    end
  end
  while true do
    if M.passP then
      if not Pass(M, deadline) then
        return false
      end
    elseif M.at <= M.size then
      Row(M, M.hItem[M.at], M.hKey[M.at], now)
      M.at = M.at + 1
    elseif M.staleAt <= M.staleCount then
      Row(M, M.stale[M.staleAt], -1, now)
      M.staleAt = M.staleAt + 1
    elseif WantsMore(M) then
      if not Pass(M, deadline) then
        return false
      end
    else
      break
    end
    if not M.toldFirst and R.n >= M.first then
      M.toldFirst = true
      Rows.Tell(R)
    end
    if Clock.Ms() >= deadline then
      Rows.Tell(R)
      return false
    end
  end
  if R.unmade > 0 or R.hinted > 0 then
    Index.Sweep()
  end
  Rows.Done(R)
  return true
end

-- A step that threw ends the job as failed: the taker is told the reading is over, with the rows it had.
local function Ended(job, reason)
  local R = job.reading.R
  if reason == "failed" and R.pending then
    R.failed = true
    Rows.Done(R)
  end
end

local function New(caller)
  local M = { R = Rows.New(COLUMNS), hKey = {}, hItem = {}, stale = {}, ok = {}, cats = {}, slots = {}, doneRun = {}, run = 0,
    w1 = {}, w2 = {}, w3 = {}, w4 = {}, w5 = {}, wordItems = {}, spare = {}, spareTo = {}, spareCount = 0 }
  M.job = { name = "reading: the market", rank = Work.SCREEN, step = Step, done = Ended, reading = M }
  M.R.job = M.job
  held[caller] = M
  return M
end

-- Reads the filters of a spec into the reading's state: the flags a code must have, the categories, the times.
local function Filters(M, spec, now)
  M.deal, M.fast, M.scalp = false, false, false
  for i = 1, spec.ticks and #spec.ticks or 0 do
    local name = TICKS[spec.ticks[i]]
    if not name then
      error("Readings.Market: no tick \"" .. tostring(spec.ticks[i]) .. "\"", 3)
    end
    M[name] = true
  end
  for flags = 0, 255 do
    M.ok[flags] = flags % 2 == 1 and flags >= Index.HAS and (not M.deal or flags % 32 >= Index.DEAL)
      and (not M.fast or flags % 64 >= Index.FAST) and (not M.scalp or flags % 128 >= Index.SCALP)
  end
  M.catOk, M.slotOk = nil, nil
  if spec.categories then
    for code in pairs(M.cats) do
      M.cats[code] = false
    end
    for slot = 0, 15 do
      M.slots[slot] = false
    end
    for i = 1, #spec.categories do
      local code = CODE[spec.categories[i]] or 0
      M.cats[code], M.slots[SLOT[code] or 0] = true, true
    end
    M.catOk, M.slotOk = M.cats, M.slots
  end
  M.fileOk, M.takes = spec.filed, spec.takes
  M.fresh = spec.fresh and FRESH or nil
  M.seenAfter = spec.seenWithin and now - spec.seenWithin or 0
  M.seenFrom = spec.seenWithin and Saved.Minutes(now - spec.seenWithin) or 0
end

function Readings.Market(caller, spec, changed, quiet)
  local M = held[caller] or New(caller)
  M.job.label = not quiet and "Reading the Market" or nil
  local sort = spec.sort or "sales"
  local code = sort == "name" and NAME or Index.SORTS[sort]
  if not code then
    error("Readings.Market: no sort \"" .. tostring(sort) .. "\"", 2)
  end
  local down = spec.down ~= false
  Index.Check()
  local now = Clock.Seconds()
  Filters(M, spec, now)
  M.sort, M.page, M.div, M.mod, M.code = sort, code.page, code.div, code.mod, code
  M.turned = down == code.flip
  M.limit, M.first = spec.limit or 300, spec.first or 12
  M.words = spec.words ~= nil and spec.words ~= ""
  M.wordCount = M.words and Names.Match(spec.words, M.wordItems) or 0
  M.run, M.passes, M.taken, M.size, M.at, M.left, M.most = M.run + 1, 0, 0, 0, 1, 0, PASSES
  M.staleCount, M.staleAt, M.boundKey, M.boundItem, M.toldFirst, M.passP = 0, 1, nil, nil, false, nil
  M.spareCount = 0
  local R = M.R
  Rows.Clear(R, down, changed)
  R.unmade, R.hinted, R.matched, R.passes, R.failed, R.now, R.made = 0, 0, 0, 0, false, now, 0
  M.bareMost, R.bareCount, R.bare = spec.bare or 0, 0, R.bare or {}
  Readings.Begin(caller, M.job)
  return R
end

-- Whether a reading by words found the item.
local function Worded(M, item)
  for i = 1, M.wordCount do
    if M.wordItems[i] == item then
      return true
    end
  end
  return false
end

function Readings.Replace(caller, item)
  local M = held[caller]
  if not M or M.run == 0 then
    return nil
  end
  local R = M.R
  local slot, key = nil, -1
  for position = 1, R.n do
    if R.item[R.order[position]] == item then
      slot = R.order[position]
      key = R.key[slot]
      Rows.Remove(R, position)
      break
    end
  end
  for i = 1, slot == nil and M.spareCount or 0 do
    if R.item[M.spare[i]] == item then
      slot = M.spare[i]
      key = R.key[slot]
      M.spare[i], M.spareCount = M.spare[M.spareCount], M.spareCount - 1   -- (the spares have no order)
      break
    end
  end
  M.doneRun[item] = M.run
  local F = Figures.Of(item, Clock.Seconds())
  local placed, passes = nil, Passes(M, F, item) and (not M.words or Worded(M, item))
  if passes then
    slot = slot or Rows.Slot(R)
    Fill(M, slot, F, item, key)
    Place(M, slot)
  end
  if R.n < M.limit and M.spareCount > 0 then
    Spares(M)                   -- (a row gone: the best spare takes the place at the end)
  end
  for position = 1, passes and R.n or 0 do
    if R.order[position] == slot then
      placed = position
      break
    end
  end
  Rows.Tell(R)
  return placed
end

function Readings.More(caller, limit)
  local M = held[caller]
  local R = M and M.R
  if R and (R.pending or M.job.life and not M.job.life.ended) then
    error("Readings.More: the reading is still under way", 2)   -- (its taker told of its end, its step not yet over)
  end
  if not R or M.run == 0 or limit <= M.limit or M.left <= 0 and M.spareCount == 0 then
    return false
  end
  M.limit, M.most = limit, M.passes + PASSES
  Spares(M)
  R.pending, R.failed, R.doneMs = true, false, 0
  jobOf[caller] = M.job
  Work.Add(M.job)
  return true
end

local place = { filed = 0, category = 0 }   -- Matches' scratch: an item's place, as Placed reads it off F

function Readings.Matcher(spec, M)
  M = M or { ok = {}, cats = {}, slots = {}, patterns = {}, R = { now = 0 } }
  Filters(M, spec, Clock.Seconds())
  M.patternCount = Names.Patterns(spec.words or "", M.patterns)
  return M
end

function Readings.Matches(M, item, now)
  if M.patternCount > 0 and not Names.Holds(M.patterns, M.patternCount, item) then
    return false
  end
  place.category, place.filed = Figures.Place(item)
  local unfiled = M.fileOk ~= nil and place.filed == 0
  if not Placed(M, place) then
    return false, unfiled
  end
  M.R.now = now
  return Passes(M, Figures.Of(item, now), item), unfiled
end

GM.Readings = Readings
