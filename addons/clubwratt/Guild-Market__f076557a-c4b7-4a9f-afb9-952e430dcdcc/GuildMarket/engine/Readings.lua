-- Readings: the Market's reading, and how any reading is started and cancelled.
--
-- A reading answers a screen: "the first so many items by this sort under these filters", and on the screen's ask
-- the next so many (Readings.More). It is a job of rank SCREEN whose rows the caller takes through a `Rows` holder
-- (engine/Rows.lua states the holder and the taker).
--
--   Readings.Market(caller, spec, changed, quiet, before) -> R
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
--                             reading's clock (Relevance.Fresh)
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
--       before    another caller, whose Market reading ended and was of this very spec: an item it made whose figures
--                 rest on nothing that moved since (Figures.Rests, the rule of a tooltip kept) is taken as it was made
--                 there and not made again. Not by name, where a rank may have moved
--     R's columns, by slot: item, kind, level, quality, each, stack, total, trader, ends, seller (the listing that
--     stands for the item: its kind, level and quality, price for one, stack, price, trader number, end and
--     seller's place), price, conf, how (the Fair Price of that level), margin, percent, deal, why, frame, tier,
--     wait, fast, scalp, count, units, traders, lowEach, lowTrader, put, seenAt, soonest, seen, known, outside,
--     outsideFits: each the field of that name of Figures' record, copied as the row was made.
--     R.now       the clock of the ask: what the cells' ages and colours, and the filters by time, read
--     R.unmade    how many items the pass met that were never made and that this reading did not take: above 0 the
--                 rows are true and items are missing from among them; the index makes them (Index.Need) and says
--                 "index settled" when it has
--     R.hinted    how many items the pass met whose record is of facts that moved since or of another recipe: ordered
--                 by it like any, and made anew by the index, which says "index settled" when it has
--     R.matched   how many items passed the filters by their codes: the whole match, whatever the limit
--     R.past      as it ends, how many items that pass stand past the limit: the rows made and waiting, and those the last
--                 pass left out, which `unsure` counts where they may not all match: the spec
--                 `takes` and they were not held to it, or records were out of date (R.hinted)
--     R.passes    how many times the index was passed
--     R.made      how many items the reading's steps priced (Figures.Of), its steps on included (Readings.More)
--     R.kept      how many it took as `before` had made them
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
--   Readings.Long(item) -> true or false
--                                 whether Readings.Replace of the item, which makes it whole in the caller's own step,
--                                 would take longer than a step may (an item of thousands of facts: Index.Cost): its
--                                 caller reads the ask again instead, whose steps make it in pieces
--   Readings.More(caller, limit) -> true or false
--                                 the caller's Market reading, ended, goes on to `limit` rows: the rows standing
--                                 stay as they are, with their figures, and the next ones by the sort come after
--                                 them (the taker is told them as any reading's), as a reading of that limit would
--                                 take them: the spares first, then a pass for the candidates beyond the last one
--                                 taken, so as many candidates are made in all as a reading of `limit` makes
--                                 (limit + SLACK). False, with nothing begun, where no more can come: the limit is
--                                 not above the reading's, or the match is passed whole and no spare waits
--   Readings.Let(caller)          the same, and nothing of the reading's job is held here any more: for an engine reading
--                                 whose holder is let go
--   Readings.Begin(caller, job)   for the other readings of the engine: cancels the caller's reading and adds `job`
--   Readings.Matcher(spec [, M]) -> M   one item at a time held to a Market spec's filters and words (its sort,
--                                 limit, first and bare aside): a mark a page draws (features/market's saved
--                                 searches). M is filled again where it is handed back; the words' items are not
--                                 walked, so an item met after it was made is held to them all the same
--   Readings.Matches(M, item, now, F) -> taken, unfiled   whether a reading of that spec would take the item, by its
--                                 figures made now (Figures.Of). A heavy item (Long) is not made for it: nil, not known,
--                                 until it is handed made (F, Figures.Of's record of it). Its name and its category are held first, from the
--                                 name and the kept answers alone, so an item they leave out is never made.
--                                 unfiled: true where its name passed, the spec files by a trader's Browse tab
--                                 (`filed`) and the item's filing was never asked: held to `categories` meanwhile, as
--                                 a reading holds it, and worth asking about (the reading's `bare`)
--
-- The three steps (docs/ARCHITECTURE.md, section 5), after the records saved before the UI load are read back
-- (IndexRecords.Read: the first reading of a UI load, a few steps) and, for a reading by name, the names ranked
-- (NameOrder.Make: the first such reading of a UI load ranks every item, a later one only where items came since).
-- By name the code is the item's rank, which is the figure itself: a row is ordered by it, and an item named since
-- the ranks were made takes its rank as its row is made (NameOrder.Place; Readings.Replace too):
--   1. One pass of the index: numbers only. The limit + SLACK best by the sort's code are kept (a heap, the
--      lesser item number first among equal codes), and up to STALE_MOST items never made or whose facts moved beside
--      them. With the Deals tick an item near a deal is a candidate too (IndexRecords' NEAR): its record may be a day
--      old, and its row's own figures say whether it is one.
--   2. The candidates are made with Figures.Of in the order of their codes; one that no longer passes is dropped;
--      each row is put at the place its true figure gives it (so a row whose figure moved it is re-placed), and
--      the first screen is told as soon as it stands, while R.pending says the order is not final.
--   3. Where fewer rows than the limit stand and the pass left items out, or where the worst code taken is a step
--      of a scale (IndexRecords.Exact says no) shared by a row that stands and by items left out, the pass runs again
--      for the next candidates, PASSES times at the most.
-- A row made that falls past the limit is kept as a SPARE (its slot holds its figures): Readings.More puts the
-- spares in first, and Readings.Replace finds an item among them, so no item has two rows.
-- A stale code can cost a row its place for one reading. It cannot show a wrong figure: every figure of a row is
-- Figures.Of's, made in this reading, or in the one `before` it where nothing it rests on moved.
local GM = GuildMarket
local Clock = GM.Clock
local Pages = GM.Pages
local Work = GM.Work
local Saved = GM.Saved
local Items = GM.Items
local Names = GM.Names
local Figures = GM.Figures
local Records = GM.IndexRecords
local Index = GM.Index
local NameOrder = GM.NameOrder
local Rows = GM.Rows
local Relevance = GM.Relevance

local Readings = {}

local SLACK = 64          -- candidates taken beyond the limit
local STALE_MOST = 64     -- items never made or whose facts moved that a reading takes
local PASSES = 4          -- the most passes of one reading: so many times limit + SLACK candidates at the most
local RECIPE_AT, BARE_AT = Records.RECIPE_AT, Records.BARE_AT
local SHORT_RECIPE_AT, RECIPES = Records.SHORT_RECIPE_AT, Records.RECIPES
local RANKS = 2 ^ 52      -- past every rank: an item with none is ordered as this, last either way
-- The sort by name beside IndexRecords' SORTS: page 4 is NameOrder's ranks, a greater rank further on A to Z, so "down"
-- is Z to A. A rank can be a fraction (one placed half way): the code holds it to 1/256.
local NAME = { page = 4, div = 2 ^ -8, mod = RANKS, flip = false, unit = RANKS, center = 0, exactTo = RANKS }
local NONE = {}           -- the page of ranks past their end: no item there has a rank yet

local COLUMNS = { "item", "kind", "level", "quality", "each", "stack", "total", "trader", "ends", "seller", "price", "conf",
  "how", "margin", "percent", "deal", "why", "frame", "tier", "wait", "fast", "scalp", "count", "units", "traders",
  "lowEach", "lowTrader", "put", "seenAt", "soonest", "seen", "known", "outside", "outsideFits", "key" }
local TICKS = { deals = "deal", fast = "fast", scalp = "scalp" }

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

function Readings.Let(caller)
  Readings.Cancel(caller)
  jobOf[caller] = nil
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

-- An item taken beside the candidates while there is room; whether it was.
local function Beside(M, item)
  if M.staleCount >= STALE_MOST then
    return false
  end
  M.staleCount = M.staleCount + 1
  M.stale[M.staleCount] = item
  return true
end

-- The first pass met an item to be made anew: never made (`state` even), of facts that moved since (over 1), or of
-- another recipe, which only counts it.
local function Met(M, item, state)
  if state % 2 == 0 then
    M.R.unmade = M.R.unmade + (Beside(M, item) and 0 or 1)
  else
    M.R.hinted = M.R.hinted + 1
    if state > 1 then
      Beside(M, item)
    end
  end
end

-- One stretch of the pass: `n` items whose three numbers lie at 1..n of the arrays, or whose short records lie at 1..n of
-- page1, page2 and page3 being nil (IndexRecords); item i is items[i], or first + i where no list is given. From M.passI
-- on, looking at the clock after each item: true once the stretch is passed, false where the deadline came first (M.passI
-- is then the next item's place).
local function PassOver(M, page1, page2, page3, n, first, items, deadline, page4)
  local ok, catOk, seenFrom, recipe, fileOk = M.ok, M.slotOk, M.seenFrom, M.recipe, M.fileOk
  local bySeen, One, LastSeen, sort = M.page == 0, Records.One, Records.LastSeen, M.page
  local looks = bySeen or seenFrom > 0
  local codes = page4 or page2 and (sort == 1 and page1 or sort == 2 and page2 or page3) or nil
  local recipes, recipeAt = page2 or page1, page2 and RECIPE_AT or SHORT_RECIPE_AT
  local div, mod, turned = M.div, M.mod, M.turned
  local boundKey, boundItem, hKey, hItem = M.boundKey, M.boundItem, M.hKey, M.hItem
  local firstPass = M.passes == 0
  local R, bareLeft = M.R, firstPass and M.bareMost - M.R.bareCount or 0
  for i = M.passI, n do
    local n1 = page1[i]
    local flags = n1 % 256
    local item = items and items[i] or first + i
    local filed = fileOk and ok[flags] and Records.Filed(item, page3 and page3[i] or One(item, 3, n1)) or 0    -- (0 never asked)
    local seen = looks and ok[flags] and LastSeen(item, n1, page2 and page2[i], page3 and page3[i]) or 0
    if bareLeft > 0 and (n1 >= BARE_AT or fileOk and filed == 0) and ok[flags] and seen >= seenFrom then
      bareLeft, R.bareCount = bareLeft - 1, R.bareCount + 1
      R.bare[R.bareCount] = item
    end
    if firstPass and (flags % 4 ~= 1 or floor(recipes[i] / recipeAt) % RECIPES ~= recipe) then
      Met(M, item, flags % 4)
    end
    local placed
    if filed > 0 and filed ~= NOWHERE then         -- (NOWHERE, filed nowhere: by its category)
      placed = fileOk[filed] == true
    else
      placed = not catOk or catOk[floor(n1 / 256) % 16]
    end
    if ok[flags] and placed and seen >= seenFrom then
      local code = bySeen and 0 or codes and (codes[i] or 0) or One(item, sort, n1)
      local key = bySeen and seen or floor(code / div) % mod
      if turned then
        key = mod - 1 - key
      end
      if page4 and code == 0 then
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
    M.recipe = Records.Standing()
    Records.LastRead()
    if M.words then
      local w1, w2, w3, w4 = M.w1, M.w2, M.w3, M.w4
      for i = 1, M.wordCount do
        w1[i], w2[i], w3[i] = Records.Get(M.wordItems[i])
        w4[i] = M.page == 4 and NameOrder.Rank(M.wordItems[i]) or 0
      end
    end
  end
  if M.words then
    if not PassOver(M, M.w1, M.w2, M.w3, M.wordCount, 0, M.wordItems, deadline, M.page == 4 and M.w4) then
      return false
    end
  else
    while M.passP <= Records.PageCount() do
      local p = M.passP
      local n, page1, page2, page3 = Records.Page(p)
      local page4 = M.page == 4 and (Pages.Page(NameOrder.Pages(), p) or NONE)
      if not PassOver(M, page1, page2, page3, n, (p - 1) * Pages.SIZE, nil, deadline, page4) then
        return false
      end
      M.passP = p + 1
    end
    if M.passes == 0 then
      -- The items past the arrays' end were never made: some are taken, the rest counted.
      local from, to = Records.Count() + 1, Items.Count()
      local take = to - from + 1 < STALE_MOST - M.staleCount and to - from + 1 or STALE_MOST - M.staleCount
      for item = from, from + take - 1 do
        Beside(M, item)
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

-- Whether what stands for an item was seen as lately as the filters by time ask, at the reading's clock.
local function Lately(M, put, seenAt)
  return (M.seenAfter == 0 or seenAt >= M.seenAfter)
    and (not M.fresh or Relevance.Fresh(put, seenAt, M.R.now))
end

local function Passes(M, F, item)
  return F.has == 1 and (not M.deal or F.deal == 1) and (not M.fast or F.fast == 1) and (not M.scalp or F.scalp == 1)
    and Placed(M, F) and Lately(M, F.put, F.seenAt)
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

-- The items a reading has made, 1..M.madeCount in the order made: what each making rested on, and the slot of its row (0:
-- it did not pass). The place of an item among them, nothing where this reading has not made it.
local function MadeAt(M, item)
  local k = M.madeAt[item]
  return k and k <= M.madeCount and M.madeItem[k] == item and k or nil
end

local function Note(M, item, now, slot)
  local k = MadeAt(M, item)
  if not k then
    k = M.madeCount + 1
    M.madeCount, M.madeAt[item], M.madeItem[k] = k, k, item
  end
  M.madeFacts[k], M.madeShared[k] = Figures.Rests(item, now)
  M.madeSlot[k] = slot
end

-- The item as the reading before made it, where that stands: its row copied, or nothing where it did not pass there. The
-- time a filter counts from has moved on since, so a row is held to it again. True where the item is dealt with.
local function Kept(M, item, key, now)
  local B = M.before
  local k = B and MadeAt(B, item)
  if not k then
    return false
  end
  local facts, shared = Figures.Rests(item, now)
  if B.madeFacts[k] ~= facts or B.madeShared[k] ~= shared then
    return false
  end
  local R, from, slot = M.R, B.madeSlot[k], 0
  local A = B.R
  if from > 0 and Lately(M, A.put[from], A.seenAt[from]) then
    slot = Rows.Slot(R)
    for i = 1, #COLUMNS do
      local column = COLUMNS[i]
      R[column][slot] = A[column][from]
    end
    R.sort[slot], R.tie[slot], R.key[slot] = A.sort[from], A.tie[from], key
    Place(M, slot)
  end
  Note(M, item, now, slot)
  R.kept = R.kept + 1
  return true
end

-- Makes one candidate's figures and, where it passes, its row. False where the deadline came before they were made: the
-- next step asks for the same candidate, and goes on with it.
local function Row(M, item, key, now, deadline)
  if MadeAt(M, item) or Kept(M, item, key, now) then
    return true
  end
  local F, slot = Figures.Of(item, now, deadline), 0
  M.job.midway = F == nil
  if not F then
    return false
  end
  M.R.made = M.R.made + 1
  if Passes(M, F, item) then
    slot = Rows.Slot(M.R)
    Fill(M, slot, F, item, key)
    Place(M, slot)
  end
  Note(M, item, now, slot)
  return true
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
  if Records.Exact(M.code, M.turned and M.mod - 1 - M.boundKey or M.boundKey) then
    return false
  end
  for position = 1, R.n do
    if R.key[R.order[position]] == M.boundKey then
      return true
    end
  end
  return false
end

-- The reading's steps: each piece (an item passed, a candidate made, a piece of the making of one with many facts) is
-- followed by a look at the clock, so a step ends within one piece of its deadline.
local function Step(job, deadline)
  local M = job.reading
  local R = M.R
  local now = Clock.Seconds()
  if M.passes == 0 and not M.passP then
    -- (A UI load's first reading reads back the records saved before it, then passes them; by name, the names are
    -- ranked first.)
    if not Records.Read(deadline) or M.page == 4 and not NameOrder.Make(deadline) then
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
      M.at = M.at + (Row(M, M.hItem[M.at], M.hKey[M.at], now, deadline) and 1 or 0)
    elseif M.staleAt <= M.staleCount then
      M.staleAt = M.staleAt + (Row(M, M.stale[M.staleAt], -1, now, deadline) and 1 or 0)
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
    Index.Need()
  end
  R.past, R.unsure = M.spareCount + M.left, (M.takes or R.hinted > 0) and M.left or 0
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
  local M = { R = Rows.New(COLUMNS), hKey = {}, hItem = {}, stale = {}, ok = {}, cats = {}, slots = {}, run = 0,
    madeCount = 0, madeAt = {}, madeItem = {}, madeFacts = {}, madeShared = {}, madeSlot = {},
    w1 = {}, w2 = {}, w3 = {}, w4 = {}, wordItems = {}, spare = {}, spareTo = {}, spareCount = 0 }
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
    M.ok[flags] = flags % 2 == 1 and flags >= Records.HAS and (not M.deal or flags % 32 >= Records.NEAR)
      and (not M.fast or flags % 64 >= Records.FAST) and (not M.scalp or flags % 128 >= Records.SCALP)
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
  M.fresh = spec.fresh == true
  M.seenAfter = spec.seenWithin and now - spec.seenWithin or 0
  M.seenFrom = spec.seenWithin and Saved.Minutes(now - spec.seenWithin) or 0
end

function Readings.Market(caller, spec, changed, quiet, before)
  local M = held[caller] or New(caller)
  M.job.label = not quiet and "Reading the Market" or nil
  local sort = spec.sort or "sales"
  local code = sort == "name" and NAME or Records.SORTS[sort]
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
  M.wordPatterns, M.itemsThen = M.wordPatterns or {}, Items.Count()
  M.wordPatternCount = M.words and Names.Patterns(spec.words, M.wordPatterns) or 0
  M.run, M.passes, M.taken, M.size, M.at, M.left, M.most = M.run + 1, 0, 0, 0, 1, 0, PASSES
  M.staleCount, M.staleAt, M.boundKey, M.boundItem, M.toldFirst, M.passP = 0, 1, nil, nil, false, nil
  M.spareCount, M.madeCount = 0, 0
  M.before = before ~= caller and code ~= NAME and held[before] or nil
  local R = M.R
  Rows.Clear(R, down, changed)
  R.unmade, R.hinted, R.matched, R.passes, R.failed, R.now, R.made, R.kept = 0, 0, 0, 0, false, now, 0, 0
  R.past, R.unsure = 0, 0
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
  -- (one met since the ask is in no list the ask made: its name is held to the words)
  return item > M.itemsThen and Names.Holds(M.wordPatterns, M.wordPatternCount, item)
end

function Readings.Long(item)
  return Index.Cost(item) > Work.SCREEN_MS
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
  local now = Clock.Seconds()
  local F = Figures.Of(item, now)
  local placed, passes = nil, Passes(M, F, item) and (not M.words or Worded(M, item))
  if passes then
    slot = slot or Rows.Slot(R)
    Fill(M, slot, F, item, key)
    Place(M, slot)
  end
  Note(M, item, now, passes and slot or 0)
  if M.spareCount > 0 and passes and R.n == M.limit and R.order[R.n] == slot then
    R.n, M.spareCount = R.n - 1, M.spareCount + 1      -- (fallen to the end: a spare may come before it)
    M.spare[M.spareCount] = slot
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

function Readings.Matches(M, item, now, F)
  if M.patternCount > 0 and not Names.Holds(M.patterns, M.patternCount, item) then
    return false
  end
  place.category, place.filed = Figures.Place(item)
  local unfiled = M.fileOk ~= nil and place.filed == 0
  if not Placed(M, place) then
    return false, unfiled
  end
  if not F and Readings.Long(item) then
    return nil, unfiled
  end
  M.R.now = now
  return Passes(M, F or Figures.Of(item, now), item), unfiled
end

GM.Readings = Readings
