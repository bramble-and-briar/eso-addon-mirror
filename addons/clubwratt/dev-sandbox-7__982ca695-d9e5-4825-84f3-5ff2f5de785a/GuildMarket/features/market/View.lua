-- MarketView: the Market, the add-on's first screen: the view "market", a table of the items listed with their
-- prices, deals and pace. Shown at the place `market` (the first tab), which the lookup opens too; a place that
-- shows it has its own reading and keeps its own choices.
--
-- A row is an item's number; its cells are worded (Cells, MarketWords) from the columns of the engine's reading
-- (Readings.Market) as the row comes into sight. With the Buy List tick on, the rows are the Buy List's listings
-- instead (MarketList); with the Shopping List tick on, the Shopping List's saved searches first, under a heading
-- of their own, each one line across the row (MarketSearches), then its items, listed now or not, under an "Items"
-- heading where a search stands above them (ShoppingRows: each worded from the item's own figures as the reading's
-- rows are); either list whole, whatever the filters and
-- the words say (Views: alone). The view answers every name of a row any action may ask (get: what, item, kind, link,
-- name, trader, guild, guildName, stack, total, each, ends, seller, level, quality) for the listing that stands
-- for the item, with `what` "item"; for a Buy List row, the list's entry, with `what` "entry" and `entry` its place
-- on the list (an entry is the
-- list's own whether or not its listing still stands: its button is the list's, never Buy). The tooltip beside a
-- row is the game's own of that listing's kind, with the tooltip lines under it, then where that listing can be
-- bought (Where): its guild's place this week (facts/Stands) and the guild's name.
--
-- The reading. An ask starts Readings.Market with the sort and the filters asked, for a part of the match
-- (MarketReadOn: STEP rows, and STEP more as the cursor nears their end, ui/Page.lua's more); its rows are handed
-- to the table as the engine tells them (MarketJoin), the first screen first, marked until the reading ends. The
-- place asked again as it stands (ask.kept: its kept list put back, Page.Again) reads as many rows as it held; any
-- other ask STEP again. A reading that
-- failed is begun once more; failed twice, the rows in hand stand and an empty table says so. Where the words and
-- the filters together find nothing, a second reading by the words alone counts what they find, for the empty
-- text. Each reading asked for writes one "reading:" line from the times the engine kept; one read again for the
-- weave writes its line only where it took a tenth of a second; each step on writes one line (R02) of its own.
--
-- The weave. While a place is on show, every "item touched" (a scan's page, a purchase, a sale read, the Buy
-- List) is noted; WEAVE_MS after the first, each item noted is placed again in the reading on show
-- (Readings.Replace): its row moves, comes in or goes, and the others stand. Past REPLACE_MOST items noted (a
-- forget, a large trader's read), or for an item too long to be made in one step, the same ask is read again into a second holder instead, and at its end
-- the table is brought to its order: a row that moved moves, a new one comes in at its place, one that no longer
-- passes goes, under a steady cursor. The rows on screen keep the figures they showed until then. So a scan is
-- followed at one reading every few seconds. As a read of a trader ends, whole or by a range, the ask is read again once, since it moved
-- when that trader's listings were last seen, which touches no item.
--
-- Read again while items are priced. A reading that met records of facts that moved since or of another recipe
-- (R.hinted), or a round of the index under way, stands in the order those records give and is read again once, as the
-- index settles: read every 2 s meanwhile it was some 20 readings after a UI load (console.log 126045-126115, 0.8 to
-- 1.6 s of work each) for an order that already stood nearly whole. One that met items never made (R.unmade) misses
-- rows no record can place: it is read again too, WEAVE_MS on and then at twice the wait each time, so the first rows
-- come in at once and the pricing of 40,000 items takes some seven readings and not a hundred.
--
-- Categories. The Category filter is the trader's own categories (market/Tree.lua), set in the Filters panel
-- (market/Panel.lua) with the trader search's own filters (market/Search.lua: what the reading holds a row to). An
-- item's place among them is the game's answer (facts/Answers' filing); an item its link settled, or one answered
-- before filings were asked, has none yet and goes by the Market's own category. While the tree narrows the place
-- on show, each reading of the whole ask also lists the items it met that have no answer or no filing (the
-- reading's `bare`), as many as the session may still ask about, and these are handed to Questions.Category; each
-- answer touches its item, and the weave brings it in or takes it out. With every category shown, or the place
-- gone, nothing is asked (Questions.Wanting).
--
--   MarketView.READ      "market read" (place name, rows): a first reading of a place ended
--   MarketView.READ_MB   the megabytes of room a reading is refused under (Room.For)
--
-- The Buy List tick's count is the reading's count of that filter (rows:Counted), handed at each reading and again
-- in the frame the list changes, so the tick never shows a count the list no longer has; the Shopping List's alike,
-- at each reading and at each change the Shopping List add-on tells (ShoppingList.CHANGED); the place is then read
-- again, the cursor where it stands, by the Shopping List's rule for every page (market/ShoppingAction.lua). A
-- name's marks are the Buy List's star and the Shopping List's asterisk (Words.Name, Colours.Marked).
local GM = GuildMarket
local Clock = GM.Clock
local Cells = GM.Cells
local Still = GM.Still
local Log = GM.Log
local Signal = GM.Signal
local Room = GM.Room
local Loop = GM.Loop
local Events = GM.Events
local Items = GM.Items
local Traders = GM.Traders
local Stands = GM.Stands
local Sellers = GM.Sellers
local Answers = GM.Answers
local BuyList = GM.BuyList
local Readings = GM.Readings
local Index = GM.Index
local Questions = GM.Questions
local Views = GM.Views
local Shell = GM.Shell
local Where = GM.Where
local Words = GM.MarketWords
local Join = GM.MarketJoin
local Searches = GM.MarketSearches
local List = GM.MarketList
local ShoppingList = GM.ShoppingList
local Shopping = GM.ShoppingRows
local Search = GM.MarketSearch
local ReadOn = GM.MarketReadOn

local MarketView = {}

MarketView.READ = "market read"
MarketView.READ_MB = 1
local WOVEN_SAY_MS = 100        -- a whole ask read again for the weave writes its line only where it took this long
local WEAVE_MS = 2000           -- from the first touch to the weave that brings it in
local REPLACE_MOST = 32         -- touched items placed again one by one; past that the ask is read again
local SORTS = { name = "name", conf = "conf", count = "count", age = "age", price = "lo", profit = "margin",
  percent = "return", sells = "sales", seen = "seen" }
local TICKS = { "deals", "fast", "scalp" }
local COUNT_SPEC = { limit = 1, first = 1, words = "" }

local states = {}               -- by place name
local live = nil                -- the state of the place on show

local Took, Weave, Counted, On

local function State(name)
  local S = states[name]
  if not S then
    S = { name = name, J = Join.New(), callers = { {}, {} }, side = 1, counter = {}, touched = {}, isTouched = {}, touchedCount = 0,
      spec = { ticks = {}, limit = ReadOn.STEP, first = ReadOn.FIRST } }
    S.taker = function(R, from, to) Took(S, R, from, to) end
    S.weave = function() Weave(S) end
    S.counted = function(R) Counted(S, R) end
    states[name] = S
  end
  return S
end

local function Stop(S)
  Readings.Cancel(S.callers[1])
  Readings.Cancel(S.callers[2])
  Readings.Cancel(S.counter)
  if S.timer then
    S.timer()
    S.timer = nil
  end
  -- (`placing` is left on where one threw: no reading would end again)
  S.reading, S.weaving, S.counting, S.placing, S.rows, S.wants, S.onMs = false, false, false, false, nil, nil, nil
  if live == S then
    live = nil
    Questions.Wanting(false)
  end
end

-- ---------------------------------------------------------------- the reading

local function Spec(S, ask)
  local spec, filters = S.spec, ask.filters
  spec.sort, spec.down, spec.words = SORTS[ask.sort] or "sales", ask.order ~= "up", ask.words
  spec.seenWithin, spec.fresh = Words.SeenWithin(filters.seen)
  local ticks = spec.ticks
  ticks[1], ticks[2], ticks[3] = nil, nil, nil
  for i = 1, #TICKS do
    if filters[TICKS[i]] == true then
      ticks[#ticks + 1] = TICKS[i]
    end
  end
  local narrows = Search.Spec(filters, spec)
  spec.bare = narrows and Questions.CategoriesLeft() or 0
  Questions.Wanting(narrows)
end

local function Line(S, R, how)
  Log.Add("reading R01", "the market at %s, %s by %s %s: %s rows of %s matched; first rows %s ms after the ask, the last %s ms; %s passes, %s items unmade, %s by numbers made before; %s items priced, %s as the reading before had them",
    S.name, how, S.spec.sort, S.spec.down and "down" or "up", R.n, R.matched,
    R.firstMs > 0 and R.firstMs - R.askedMs or "none", R.doneMs - R.askedMs, R.passes, R.unmade, R.hinted, R.made, R.kept)
end

-- A reading of the whole ask is the index's need: a UI load's first begins a round, a later one the round that came
-- due (Index.Need).
local function Begin(S)
  S.reading = true
  Index.Need()
  S.R = Readings.Market(S.callers[S.side], S.spec, S.taker)
end

-- The weave in `ms`, or sooner where one is due before that.
local function Soon(S, ms)
  local at = Clock.Ms() + (ms or WEAVE_MS)
  if not S.timer or S.weaveAt > at then
    if S.timer then
      S.timer()
    end
    S.timer, S.weaveAt = Events.Later("the market's weave", ms or WEAVE_MS, S.weave), at
  end
end

-- What follows every reading of the whole ask: it is read again as the index settles where records it went by are to
-- be made anew, and before that, at twice the wait each time, while items were never made; the items it met with no
-- category are asked about where a category is chosen, and a touch that came meanwhile is woven in.
local function After(S, R)
  S.settling = R.unmade > 0 or R.hinted > 0 or Index.Working()
  S.wait = R.unmade > 0 and (S.wait and S.wait * 2 or WEAVE_MS) or nil
  S.againAt = S.wait and Clock.Ms() + S.wait
  if S.wait then
    Soon(S, S.wait)
  end
  for i = 1, R.bareCount do
    Questions.Category(R.bare[i])
  end
  if S.dirty then
    Soon(S)
  end
  ReadOn.Soon(S)                -- (a step on asked while this was read)
end

local function Finish(S, R)
  S.KR, S.KJ = nil, nil
  S.rows:Final()
  Signal.Emit(MarketView.READ, S.name, Join.Count(S.J))
  After(S, R)
end

function Counted(S, R)
  if R.pending or not S.counting then
    return
  end
  S.counting = false
  S.named = not R.failed and R.passes == 1 and R.matched or nil
  Finish(S, S.R)
end

local function Ended(S, R)
  S.reading = false
  if R.failed then
    S.fails = S.fails + 1
    if S.fails < 2 then
      Join.Clear(S.J, S.rows)
      Begin(S)
      return
    end
    S.failed = true
  else
    Line(S, R, "read")
  end
  if R.n == 0 and not R.failed and S.ask.words ~= "" and Words.On(S.ask.filters) ~= "" then
    S.counting = true
    COUNT_SPEC.words = S.ask.words
    Readings.Market(S.counter, COUNT_SPEC, S.counted)
    return
  end
  Finish(S, R)
end

-- A step on has ended (ReadOn): its line, and the weave or a step on asked meanwhile.
function On(S, R)
  ReadOn.Ended(S, R)
  if S.dirty or S.againAt then
    Soon(S, not S.dirty and math.max(0, S.againAt - Clock.Ms()) or nil)
  end
  ReadOn.Soon(S)
end

function Took(S, R, from, to)
  local rows = S.rows
  if not rows or not rows:Live() then
    return
  end
  if S.placing then
    if R == S.R then
      Join.Take(S.J, rows, R, from, to)
    end
  elseif S.weaving then
    if R.pending then
      return
    end
    S.weaving = false
    if not R.failed then
      Join.Swap(S.J, rows, R)
      S.R, S.side, S.failed = R, 3 - S.side, false
      if R.doneMs - R.askedMs >= WOVEN_SAY_MS then
        Line(S, R, "woven")
      end
    end
    After(S, R)
  elseif R == S.R then
    Join.Take(S.J, rows, R, from, to)
    if not R.pending and S.onMs then
      On(S, R)
    elseif not R.pending then
      Ended(S, R)
    end
  end
end

function Weave(S)
  S.timer = nil
  local whole = S.whole or S.againAt and Clock.Ms() >= S.againAt      -- (or items were never made: their wait is over)
  if not (S.dirty or whole) or not S.rows or not S.rows:Live() or S.reading or S.weaving or S.counting then
    return
  end
  S.dirty = false
  if S.list or S.shop or S.refused then
    local place = Shell.Place()
    return place and place.name == S.name and Shell.Again()
  end
  S.whole, S.placing = false, not whole
  for i = 1, S.touchedCount do
    local item = S.touched[i]
    S.isTouched[item] = nil
    if not whole and Readings.Replace(S.callers[S.side], item) then
      S.rows:Changed(item)
    end
  end
  S.touchedCount, S.placing = 0, false
  if whole then
    S.weaving = true
    Readings.Market(S.callers[3 - S.side], S.spec, S.taker, true, S.callers[S.side])
  elseif S.againAt then
    Soon(S, S.againAt - Clock.Ms())
  end
end

-- Notes an item for the weave; past REPLACE_MOST of them, for one too long to place in one step (Readings.Long), or with
-- `whole`, the ask is to be read again.
local function Note(S, item, whole)
  S.dirty = true
  if whole or S.touchedCount >= REPLACE_MOST or Readings.Long(item) then
    S.whole = true
  elseif not S.isTouched[item] then
    S.touchedCount = S.touchedCount + 1
    S.touched[S.touchedCount], S.isTouched[item] = item, true
  end
  Soon(S)
end

-- The Buy List tick's count, drawn after its label by the reading's own rows (rows:Counted): at each reading, and
-- in the frame the list changes.
local function Counted(S, fresh)
  if S and S.rows then
    S.rows:Counted("buyList", Words.BuyListCount(BuyList.Count()))
    if ShoppingList.Present() then
      S.rows:Counted(Words.SHOPPING, Words.BuyListCount(ShoppingList.Count(fresh)))
    end
  end
end

-- The rows on show are the place's own list, standing until this reading lands (ask.kept: the place asked again, or
-- its kept list put back at his return, ui/Page.lua): they stay worded from the holder and the join that made them
-- (Holder), and this reading goes into the other holder and a join of its own. At its landing those are let go
-- (Finish), and the next such reading takes them up again.
local function Keep(S, on)
  if on and S.KR then return end        -- (asked again before the reading behind it landed: the rows on show are still KR's)
  S.KR, S.KJ = nil, nil
  if on and S.R then
    S.KR, S.KJ, S.J, S.spare, S.side = S.R, S.J, S.spare or Join.New(), S.J, 3 - S.side
  end
end

local function Read(ask, rows)
  local S = State(ask.place.name)
  Stop(S)
  S.rows, S.ask, S.fails, S.failed, S.refused, S.dirty, S.settling = rows, ask, 0, false, false, false, false
  S.named, S.wait, S.againAt = nil, nil, nil
  for item in pairs(S.isTouched) do
    S.isTouched[item] = nil     -- (by what is marked: a placing that threw has let some of the list go)
  end
  S.touchedCount, S.whole = 0, false
  S.list = ask.filters.buyList == true
  S.shop = not S.list and ask.filters[Words.SHOPPING] == true
  if not ask.kept then
    S.spec.limit = ReadOn.STEP  -- (a new list: its first rows; the place asked again reads what it held)
  end
  Keep(S, ask.kept and not (S.list or S.shop))
  Join.Reset(S.J)
  live = S
  if S.list or S.shop then
    local n = S.list and List.Read(rows, ask.sort, ask.order) or Searches.Read(rows)   -- (the searches first)
    n = n + (S.shop and Shopping.Read(rows, ask.sort, ask.order, n > 0 and Searches.ITEMS or nil) or 0)
    Counted(S)                  -- (after the list's rows: the Shopping List's count is the walk they made)
    rows:Final()
    Signal.Emit(MarketView.READ, S.name, n)
    return List.Till(S.cancel)
  end
  Counted(S, true)
  if ask.cursor == "held" and ask.given and ask.given.item then
    rows:Land(ask.given.item)
  end
  if not Room.For(MarketView.READ_MB) then
    S.refused = true
    rows:Final()
    Signal.Emit(MarketView.READ, S.name, 0)
    return S.cancel
  end
  Spec(S, ask)
  Begin(S)
  return S.cancel
end

local function Empty(ask)
  local S = states[ask.place.name]
  if S and S.refused then
    return Words.NoRoom(Room.Pool() or 0)
  elseif S and S.failed then
    return Words.FAILED
  elseif Traders.Count() == 0 then
    return Words.NO_SCAN
  elseif S and S.shop then
    return Words.EMPTY_SHOPPING
  elseif S and S.list then
    return Words.EMPTY_LIST
  end
  return Words.NoMatch(ask.words, Words.On(ask.filters), S and S.named)
end

-- ---------------------------------------------------------------- what moves the rows

Signal.On("item touched", function(item)
  local S = live
  Counted(S)
  if not S or not S.rows then
    return
  end
  if S.list then
    if List.Holds(item) or BuyList.OfItem(item, 1) then
      S.dirty = true            -- (read again once, at the next frame, however many of its items a write touches)
      Soon(S, 0)
    end
    return
  elseif S.shop then
    if Shopping.Holds(item) then
      S.rows:Changed(item)
    elseif ShoppingList.Holds(item) then
      S.dirty = true            -- an entry no scan had shown is met now: its rows read again at the weave
      Soon(S)
    end
    return
  end
  if Join.Slot(S.J, item) then
    S.rows:Changed(item)
  end
  Note(S, item, false)
end)

-- (the rows read again at a change are the Shopping List's rule for every page: market/ShoppingAction.lua)
Signal.On(ShoppingList.CHANGED, function()
  Counted(live)
end)

-- The whole ask read again once: the index has settled under a reading that waited for it, or a trader's read ended.
local function Whole(settled)
  if live and live.rows and not live.list and not live.shop and (live.settling or not settled) then
    Note(live, nil, true)
  end
end
Signal.On("index settled", function() Whole(true) end)
Signal.On("read ended", function(_, whole, _, _, _, _, covered)
  if whole or covered then Whole(false) end     -- (a search of one item moves no other listing's last seen)
end)

-- ---------------------------------------------------------------- a row's cells

-- The holder and the slot of a Market row of a place's state; nothing where the row has gone. A Shopping List
-- row's are its own record's (ShoppingRows.Of).
local function Holder(S, row)
  if S and S.shop then
    return Shopping.Of(row, Clock.Seconds()), 1   -- (none while a heavy item is made: a blank row)
  end
  local slot = S and S.KJ and Join.Slot(S.KJ, row)
  if slot then
    return S.KR, slot          -- (a row of the list on show, its reading again not landed: Keep)
  end
  slot = S and Join.Slot(S.J, row)
  if slot then
    return S.R, slot
  end
  return nil, nil
end

local function At(row, place)
  return Holder(states[place.name], row)
end

-- A kind's quality, and for gear the word of its level, from what facts keep of the game's answers.
local function KindWords(item, kind)
  if kind < 1 or kind > Items.Kinds(item) then
    return 0, ""
  end
  local _, subtype, level, quality = Items.Kind(kind)
  if Items.Sort(item) ~= Items.GEAR then
    return quality, ""
  end
  return quality, Cells.Level(Answers.Rank(subtype * 51 + level))
end

local function NameCell(row, place)
  if row < 0 then
    local L = List.Of(row, Clock.Seconds())
    local quality, level = 0, ""
    if L.held == 1 then
      quality, level = KindWords(L.item, L.kind)
    end
    return Words.Name(List.Name(row), level, quality, true, ShoppingList.Marked(L.item))
  end
  local R, slot = At(row, place)
  if not R then
    return ""
  end
  local quality, level = KindWords(row, R.kind[slot])
  return Words.Name(Items.Name(row), level, quality, BuyList.OfItem(row, 1) ~= nil, ShoppingList.Marked(row))
end

-- The icon of the kind the row's name is worded for: the listing that stands for the item.
local function IconCell(row, place)
  if row < 0 then
    local L = List.Of(row, Clock.Seconds())
    return Questions.Icon(L.item, L.held == 1 and L.kind or nil)
  end
  local R, slot = At(row, place)
  return Questions.Icon(row, R and R.kind[slot])
end

local function ConfCell(row, place)
  if row < 0 then
    local L = List.Of(row, Clock.Seconds())
    return L.held == 1 and Words.Conf(L.price, L.conf) or ""
  end
  local R, slot = At(row, place)
  return R and Words.Conf(R.price[slot], R.conf[slot]) or ""
end

local function CountCell(row, place)
  if row < 0 then
    local L = List.Of(row, Clock.Seconds())
    return L.held == 1 and Words.Count(L.count) or ""
  end
  local R, slot = At(row, place)
  return R and Words.Count(R.count[slot]) or ""
end

local function AgeCell(row, place)
  if row < 0 then
    local now = Clock.Seconds()
    local L = List.Of(row, now)
    return L.stands == 1 and Cells.Age(L.put, now) or ""
  end
  local R, slot = At(row, place)
  return R and Cells.Age(R.put[slot], R.now) or ""
end

local function PriceCell(row, place)
  if row < 0 then
    local L = List.Of(row, Clock.Seconds())
    return Cells.Price(L.each, L.stack, L.price)
  end
  local R, slot = At(row, place)
  return R and Cells.Price(R.each[slot], R.stack[slot], R.price[slot]) or ""
end

local function ProfitCell(row, place)
  if row < 0 then
    local L = List.Of(row, Clock.Seconds())
    return Cells.Profit(L.total, L.margin, L.stands == 1 and L.price or 0)
  end
  local R, slot = At(row, place)
  return R and Cells.Profit(R.total[slot], R.margin[slot], R.price[slot]) or ""
end

local function PercentCell(row, place)
  if row < 0 then
    local L = List.Of(row, Clock.Seconds())
    return Cells.Percent(L.percent, L.deal, L.stands == 1 and L.price or 0)
  end
  local R, slot = At(row, place)
  return R and Cells.Percent(R.percent[slot], R.deal[slot], R.total[slot] > 0 and R.price[slot] or 0) or ""
end

local function SellsCell(row, place)
  if row < 0 then
    return Cells.Sells(List.Of(row, Clock.Seconds()).tier)
  end
  local R, slot = At(row, place)
  return R and Cells.Sells(R.tier[slot]) or ""
end

local function SeenCell(row, place)
  if row < 0 then
    local now = Clock.Seconds()
    local L = List.Of(row, now)
    return L.stands == 1 and Cells.Seen(L.seen, now, Still.There(L.put, L.seen, now)) or L.waits == 1 and "" or Words.GONE
  end
  local R, slot = At(row, place)
  if not R then
    return ""
  end
  local seen, put = R.seenAt[slot], R.put[slot]
  return Cells.Seen(seen, R.now, Still.There(put, seen, R.now))
end

-- The gold frame of a super deal: the engine's record says which row has it. A Buy List row has none.
local function Frame(row, place)
  if row < 0 then
    return nil
  end
  local R, slot = At(row, place)
  return R and R.frame[slot] == 1 and "gold" or nil
end

-- ---------------------------------------------------------------- what an action reads of a row

local function SellerName(trader, place)
  if trader >= 1 and place >= 1 and place <= Sellers.Open(trader) then
    return Sellers.Name(Sellers.At(place))
  end
  return nil
end

local function GuildOf(trader)
  if trader >= 1 and trader <= Traders.Count() then
    return Traders.Guild(trader)
  end
  return nil, nil
end

-- A Buy List row: the list's entry, the listing put on the list, with its end and seller where the facts hold it
-- standing.
local function ListGet(row, name)
  local L = List.Of(row, Clock.Seconds())
  if name == "what" then
    return "entry"
  elseif name == "entry" then
    return L.place
  elseif name == "name" then
    return List.Name(row)
  elseif name == "link" then
    return L.held == 1 and Items.Link(L.item, L.kind) or nil
  elseif name == "guild" then
    return L.guild ~= 0 and L.guild or nil
  elseif name == "guildName" then
    return L.guild ~= 0 and List.GuildName(row) or nil
  elseif name == "trader" then
    return L.trader ~= 0 and L.trader or nil
  elseif name == "ends" then
    return L.stands == 1 and L.ends or nil
  elseif name == "seller" then
    return L.stands == 1 and SellerName(L.trader, L.seller) or nil
  elseif name == "item" or name == "kind" or name == "stack" or name == "total" or name == "each" then
    return L[name]
  end
  return nil
end

local COLUMN = { kind = "kind", trader = "trader", stack = "stack", total = "total", each = "each", ends = "ends",
  level = "level", quality = "quality" }

local function Get(row, name)
  if type(row) ~= "number" then
    return Searches.Get(row, name)
  elseif row < 0 then
    return ListGet(row, name)
  end
  local R, slot = Holder(live, row)
  if not R then
    return nil
  end
  if name == "what" then
    return "item"
  elseif name == "item" then
    return row
  elseif name == "name" then
    return Items.Name(row)
  elseif name == "link" then
    return Items.Link(row, R.kind[slot])
  elseif name == "guild" then
    return (GuildOf(R.trader[slot]))
  elseif name == "guildName" then
    return (select(2, GuildOf(R.trader[slot])))
  elseif name == "seller" then
    return SellerName(R.trader[slot], R.seller[slot])
  elseif COLUMN[name] then
    return R[COLUMN[name]][slot]
  end
  return nil
end

local function Beside(row, place)
  if type(row) ~= "number" then
    return Searches.Beside(row)
  elseif row < 0 then
    local L = List.Of(row, Clock.Seconds())
    if L.held ~= 1 then
      return nil
    end
    return Items.Link(L.item, L.kind), L.stack
  end
  local R, slot = At(row, place)
  if not R then
    return nil
  end
  return Items.Link(row, R.kind[slot]), R.stack[slot]
end

-- Under the tooltip beside a row: where its listing can be bought, by its guild (a Buy List row's own, kept with it).
local function BesideWords(row, place, add)
  local guildId, guildName
  if type(row) ~= "number" then
    return
  elseif row < 0 then
    local guild = List.Of(row, Clock.Seconds()).guild
    guildId, guildName = guild ~= 0 and guild or nil, guild ~= 0 and List.GuildName(row) or nil
  else
    local R, slot = At(row, place)
    if not R then
      return
    end
    guildId, guildName = GuildOf(R.trader[slot])
  end
  Where.Add(add, row < 0 and "buy list" or "market", guildName, guildId and Stands.Place(guildId, Clock.Seconds()))
end

local function Column(id, cell, first)
  return { id = id, header = Words.HEADERS[id], cell = cell, sorts = first ~= nil, first = first,
    kind = id == "name" and "name" or id == "conf" and "symbol" or "figure",
    about = Words.ABOUT[id == "name" and ShoppingList.Present() and "nameShopping" or id] }
end

Signal.Declare(MarketView.READ)

Views.Declare({
  name = "market",
  columns = {
    { id = "icon", kind = "icon", header = "", width = 48, cell = IconCell, about = Words.ABOUT.icon },
    Column("name", NameCell, "up"), Column("conf", ConfCell, "down"), Column("count", CountCell, "down"),
    Column("age", AgeCell, "down"), Column("price", PriceCell, "up"), Column("profit", ProfitCell, "down"),
    Column("percent", PercentCell, "down"), Column("sells", SellsCell, "down"), Column("seen", SeenCell, "down"),
  },
  sort = { column = "sells", order = "down" },
  reset = { column = "seen", order = "down" },
  filters = ShoppingList.Present() and Words.WITH_SHOPPING or Words.FILTERS,
  stick = ShoppingList.Present() and Words.SHOPPING or nil,
  read = function(ask, rows)
    local S = State(ask.place.name)
    S.cancel = S.cancel or function() Stop(S) end
    return Read(ask, rows)
  end,
  more = function(place, left)
    local S = states[place.name]
    if S and live == S then
      ReadOn.Ask(S, left)
    end
  end,
  reading = Words.READING,
  empty = Empty,
  frame = Frame,
  heading = Searches.Heading,
  span = Searches.Span,
  beside = Beside,
  words = BesideWords,
  get = Get,
})

GM.MarketView = MarketView
