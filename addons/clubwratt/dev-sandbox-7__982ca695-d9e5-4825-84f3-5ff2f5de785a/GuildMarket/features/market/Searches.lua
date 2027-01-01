-- MarketSearches: the Market's Saved Searches, over the Shopping List's items while its tick is on: each search a line,
-- and under it the items it finds (James, 2026-12-28: "I want the saved searches to actually show the items that it matches
-- when I'm looking at the shopping list page. We should see the search so we can edit it, but I also want to see under that
-- the list of items that it's matching"). They stand under the "Saved Searches" heading, and the list's own items after
-- them under an "Items" heading (ITEMS: the Market's view hands it to ShoppingRows.Read where a search stands above); his
-- word of 2026-12-21: "put the custom searches at the top, above the table". They are the active Shopping List's saved
-- searches (game/ShoppingList), in its order, every one whatever words are typed (the tick is alone: ui/Views.lua).
--
-- A search's section, a section of its own to the triggers (Group):
--   its line     a span row (Views: span) of its words and what it narrows to (TradeSearch.Describe)
--   its items    the first MOST the Market shows for it, in the order the columns are sorted by, each worded as any item of
--                the page (ShoppingRows.Of) and with a Market row's own press, actions and card
--   its last     where more match, how many; where no item stands, one quiet line instead that says why: still to be read,
--                none found, no room
-- Every line that is no item answers as its search: its press sets the Market's filters to the search and shows the regular
-- Market (Nav's market `kinds`: market/Panel.lua's applySearch), and its Actions list changes or removes it.
--
-- What a search finds is what the Market shows with that search set: the one spec of its filters (MarketFinds.Spec, by
-- MarketSpec) read by the one reading (Readings.Market), in the holder of the place's own that the page does not use
-- meanwhile. The lines stand at once; then one search is read after another, and its rows come in under its line as its
-- reading ends, under a steady cursor (ui/Table.lua, Weaving). The place asked again hands the rows it held, and reads only
-- what is due: a search not read yet, or one that found or now finds an item touched since (WEAVE_MS after the first touch;
-- all of them past TOUCHED_MOST items, or once a trader was read). The searches due are one round, read to its end before
-- what was touched meanwhile is looked at, and REST times its length passes before the next: so every search has its turn,
-- and a scan under way with many searches is followed more slowly and not worked at without end. A search that met items
-- not priced yet, or asked where the trader files some, may be short of rows: it is read again WEAVE_MS on and then at twice
-- the wait each time, and once as the index settles, as the Market's own reading is (market/View.lua).
--
-- A row. An item found by a search is the item's number and, over it, the search's own number times EACH: so an item under two
-- searches and among the list's items is three rows, each told from the others by all that holds a row (the table, its
-- cursor, a press held), and every row of the Market is of the item Searches.Item says. A line is a text: "search " and the
-- search's id, and the same with a word after it for the line at the section's end. What is held is MOST numbers a search at
-- the most, let go as a new order is asked for or the screen goes down; as the tick goes off its lines alone stay, for the
-- page on show until the Market's own rows land.
--
--   Searches.Read(rows, ask, caller) -> n   hands the table the searches' sections, before the items, and reads what is due
--                                     into the caller's holder from the next frame on; n searches
--   Searches.Stop()                   the page's reading is over: no search is read on
--   Searches.Let()                    what is held of them goes
--   Searches.Item(row) -> item        the item a row of the Market is of: an item's own row, or one under a search
--   Searches.ITEMS                    the heading row over the list's items, below the searches
--   Searches.Heading(row)             a heading's words (the searches' or the items'), nil for any other row
--   Searches.Group(row)               the section a row is of: its search's number; nil for the list's items and any other row
--   Searches.Span(row) -> words, icon a line of a search and, on the search's own, its mark (with the Short List's green
--                                     star before the words where the search is on it); nil for any other row
--   Searches.Get(row, name)           what a line answers: what "search", search (its id on the list), name (its line)
--   Searches.Beside(row) -> nil, title, text   the panel beside a line: the search, and how it runs
local GM = GuildMarket
local Clock = GM.Clock
local Colours = GM.Colours
local Text = GM.Text
local Signal = GM.Signal
local Room = GM.Room
local Work = GM.Work
local Events = GM.Events
local Index = GM.Index
local Readings = GM.Readings
local Questions = GM.Questions
local ShoppingList = GM.ShoppingList
local TradeSearch = GM.TradeSearch
local Spec = GM.MarketSpec
local Finds = GM.MarketFinds

local Searches = {}

local EACH = 2 ^ 24             -- (past every item's number)
local MOST = GM.MarketReadOn.STEP       -- a search's items on the page: as many as the Market reads of a match at first (20)
local WEAVE_MS = 2000           -- from the first touch to the reading that brings it in, as the Market's own weave
local TOUCHED_MOST = 32         -- touched items held to each search one by one; past that every search is read again
local REST = 2                  -- so many times the length of a round of readings passes before the next: a third of the time

local HEADING = "Saved Searches"
Searches.ITEMS = "Items"
local ICON = "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_search_64.dds"   -- the game's own search mark
-- (no button named: the strip names each press, and a letter is no button on a PlayStation's pad; James,
-- 2026-12-21: "A isnt even a button on my controller")
local ABOUT = "The items it finds stand under it, the first " .. Text.Count(MOST) .. " in the order the list is sorted by. "
  .. "Opened, it shows all of them in the Market, as if you had typed the search yourself. The Shopping List also searches "
  .. "for it at every trader, along with the list's items."
local READING = "Finding its items..."
local NONE = "No item seen at a trader matches it."
local NONE_YET = "None among the first it looked at. More may match."
local FAILED = "Its items could not be read. They are tried again when the list is next opened."

local listed = {}               -- the library's searches, as Read reads them
local groups, count = {}, 0     -- the sections, in the list's order
local held = {}                 -- by search id: its section: { id, place (its number), line, row, quiet, more (its three lines),
                                -- rows (those under its line, in order), n (the items among them), said (its last's words),
                                -- due (to be read), again (due at the next Read,
                                -- or as there is room), fails, short (rows may be
                                -- missing), settling (due as the index settles) }
local places, placed = {}, 0    -- by search id: its number, the same for the UI load
local lines = {}                -- by line: its section
local shown = nil               -- the page's rows: { rows, sort, order, caller }
local reading = nil             -- the section whose search is being read
local touched, touchedCount, whole = {}, 0, false   -- the items touched since they were read; or every search is to be
local settled = false           -- the index has settled since: those that went by records it was to make anew are to be
local roundAt, restTill = nil, 0        -- since when the round under way is read; when the next may begin
local wait, againAt = nil, nil          -- the wait before those short of rows are read again; when it is over
local weaveAt = nil
local want, wanted = {}, {}     -- scratch of Put: the rows a section is to have, in order and by row

-- The line a search is shown by: its words, then what it narrows to.
local function Line(search)
  local words, rest = TradeSearch.Describe(search)
  if words and rest ~= "" then
    return words .. TradeSearch.DASH .. rest
  end
  return words or rest
end

local function Live()
  return shown ~= nil and shown.rows:Live()
end

-- ---------------------------------------------------------------- a section's rows

-- The section's rows become its items (want[1..n], as rows) and, with `said`, its last line. A row that goes gives its place
-- to one that comes, so a cursor on it stands on that one; the rest move, come and go as any rows woven in.
local function Put(g, n, said)
  local rows, mine, at = shown.rows, g.rows, 1
  g.n, g.said = n, said
  if said then
    n = n + 1
    want[n] = g.n > 0 and g.more or g.quiet
  end
  for i = 1, count do
    at = at + 1
    if groups[i] == g then
      break
    end
    at = at + #groups[i].rows
  end
  for j = 1, n do
    wanted[want[j]] = true
  end
  for j = 1, #mine do
    wanted[mine[j]] = wanted[mine[j]] and "stands" or nil
  end
  local new = 1
  for j = #mine, 1, -1 do
    if not wanted[mine[j]] then
      while new <= n and wanted[want[new]] == "stands" do
        new = new + 1
      end
      if new <= n then
        rows:Place(want[new], at + j + 1)
        rows:Remove(mine[j])
        mine[j], wanted[want[new]] = want[new], "stands"
      else
        rows:Remove(table.remove(mine, j))
      end
    end
  end
  for j = 1, n do
    local row = want[j]
    wanted[row] = nil
    if mine[j] ~= row then
      for k = j + 1, #mine do
        if mine[k] == row then
          table.remove(mine, k)
          break
        end
      end
      table.insert(mine, j, row)
      rows:Place(row, at + j)
    end
    rows:Changed(row)
  end
end

-- How many more match than stand: the reading's count, or as much of it as is sure where the rest are not held to the
-- search's own filters yet.
local function More(R)
  if R.past == 0 then
    return nil
  elseif R.past > R.unsure then
    return Text.Count(R.past - R.unsure) .. ((R.unsure > 0 or R.unmade > 0) and "+ more" or " more")
  end
  return "More may match"
end

-- Why no item stands under a search: rows may be missing, or the reading stopped short of the match's end.
local function Without(g, R)
  return Colours.Dim(g.short and READING or R.past > 0 and NONE_YET or NONE)
end

local function Land(g, R)
  for position = 1, R.n do
    want[position] = g.place * EACH + R.item[R.order[position]]
  end
  local asked = false
  for i = 1, R.bareCount do
    asked = Questions.Category(R.bare[i]) or asked
  end
  g.short, g.settling = R.unmade > 0 or asked, R.unmade > 0 or R.hinted > 0 or Index.Working()
  if R.n > 0 then
    Put(g, R.n, More(R))
  else
    Put(g, 0, Without(g, R))
  end
end

-- ---------------------------------------------------------------- the readings, one after another

local Next, Weave
local turn, unturn = Events.Timer("the next saved search's items", function() Next() end)
local weave, unweave = Events.Timer("the saved searches' weave", function() Weave() end)

-- The weave in `ms`, or as the rest between two rounds is over, unless one comes before that.
local function Soon(ms)
  local now = Clock.Ms()
  local at = math.max(now + ms, restTill)
  if Live() and not (weaveAt and weaveAt <= at) then
    weaveAt = at
    weave(at - now)
  end
end

-- No search is due: the round is over, and what waits for the next is given its time.
local function Rest()
  local now = Clock.Ms()
  if roundAt then
    restTill, roundAt = now + REST * (now - roundAt), nil
    unweave()                     -- (one asked for during the round knew nothing of this rest)
    weaveAt = nil
    local short = false
    for i = 1, count do
      short = short or groups[i].short
    end
    if not short then
      wait, againAt = nil, nil
    elseif not againAt then       -- (the wait before is over, and this round was its reading)
      wait = wait and wait * 2 or WEAVE_MS
      againAt = now + wait
    end
  end
  if againAt then
    Soon(math.max(0, againAt - now))
  end
  if settled or whole or touchedCount > 0 then
    Soon(settled and 0 or WEAVE_MS)
  end
end

-- A search's reading has ended. (The next begins at the next frame: this one's step is still under way.)
local function Took(R)
  local g = reading
  if R.pending or not g then
    return
  end
  reading = nil
  if not Live() then
    return
  end
  g.fails = R.failed and g.fails + 1 or 0
  if not R.failed then
    Land(g, R)
  elseif g.fails == 1 then
    g.due = true                  -- (one that failed is begun once more)
  else
    g.again = true
    if g.n == 0 then
      Put(g, 0, Colours.Dim(FAILED))
    end
  end
  turn(0)
end

function Next()
  if reading or not Live() then
    return
  end
  local g = nil
  for i = count, 1, -1 do
    g = groups[i].due and groups[i] or g
  end
  if not g then
    return Rest()
  end
  local spec = Finds.Spec(g.id)
  if not spec then
    g.due = false                 -- (without the game's model of the Browse tab a search finds nothing here: its line alone)
    Put(g, 0, nil)
    return turn(0)
  elseif not Room.For(Spec.READ_MB) then
    g.due, g.again = false, true
    if g.n == 0 then
      Put(g, 0, Colours.Dim("No room to read its items: add-on memory is at " .. Text.Whole(Room.Pool() or 0) .. " of 90 MB."))
    end
    return turn(0)
  end
  Spec.Ask(spec, shown.sort, shown.order)
  spec.limit, spec.first = MOST, MOST
  reading, roundAt, g.due = g, roundAt or Clock.Ms(), false      -- (what moves from here on makes it due again)
  Index.Need()
  Readings.Market(shown.caller, spec, Took, true)
end

-- ---------------------------------------------------------------- what moves them

local function Holds(g, item)
  local row = g.place * EACH + item
  for j = 1, g.n do
    if g.rows[j] == row then
      return true
    end
  end
  return false
end

-- The searches to be read again for an item touched: those it was under, and those that find it now (a heavy one may be: not
-- known). One item is held to every search before the next, so it is priced once.
local function Moved(item, now)
  for i = 1, count do
    local g = groups[i]
    g.due = g.due or Holds(g, item) or Finds.Takes(g.id, item, now) ~= false
  end
end

-- Between two rounds (a round under way ends first: Rest). The items touched are held to the searches a screen's share of a
-- frame at a time, from the last.
function Weave()
  weaveAt = nil
  if not Live() or roundAt then
    return
  end
  local now, untilMs = Clock.Seconds(), Clock.Ms() + Work.SCREEN_MS
  while touchedCount > 0 and not whole do
    local item = touched[touchedCount]
    touched[touchedCount], touchedCount = nil, touchedCount - 1
    Moved(item, now)
    if touchedCount > 0 and Clock.Ms() >= untilMs then
      return Soon(0)
    end
  end
  local over = againAt ~= nil and Clock.Ms() >= againAt
  for i = 1, count do
    local g = groups[i]
    g.due = g.due or whole or over and g.short or settled and g.settling
  end
  againAt = not over and againAt or nil
  for i = touchedCount, 1, -1 do
    touched[i] = nil
  end
  touchedCount, whole, settled = 0, false, false
  turn(0)
end

Signal.On("item touched", function(item)
  if count == 0 or not item then
    return
  end
  for i = 1, count do
    if Live() and Holds(groups[i], item) then
      shown.rows:Changed(groups[i].place * EACH + item)
    end
  end
  for i = 1, touchedCount do
    if touched[i] == item then
      return
    end
  end
  whole = whole or touchedCount >= TOUCHED_MOST
  if not whole then
    touchedCount = touchedCount + 1
    touched[touchedCount] = item
  end
  Soon(WEAVE_MS)
end)

local function All()
  whole = count > 0
  Soon(WEAVE_MS)
end
Signal.On("item folded", All)
Signal.On("read ended", function(_, entire, _, _, _, _, covered)
  if entire or covered then
    All()                         -- (when that trader's listings were last seen has moved, which touches no item)
  end
end)

-- (Told as often as the items touched have been made anew: under a scan, all the while.)
Signal.On("index settled", function()
  settled = count > 0
  Soon(0)
end)

Signal.On("room changed", function(room)
  if room == Room.FULL then
    return
  end
  for i = 1, count do
    groups[i].due, groups[i].again = groups[i].due or groups[i].again, false
  end
  if Live() then
    turn(0)
  end
end)

-- ---------------------------------------------------------------- the page's reading

local function Section(id, search)
  if not places[id] then
    placed = placed + 1
    places[id] = placed
  end
  local row = "search " .. tostring(id)
  local quiet = row .. " quiet"
  return { id = id, place = places[id], line = Line(search), row = row, quiet = quiet, more = row .. " more",
    rows = { quiet }, n = 0, said = Colours.Dim(READING), due = true, again = false, fails = 0, short = false,
    settling = false }
end

function Searches.Stop()
  unturn()
  unweave()
  if reading then
    reading.due = true
  end
  shown, reading, roundAt, weaveAt = nil, nil, nil, nil
end

function Searches.Let()
  Searches.Stop()
  for id in pairs(held) do
    held[id] = nil
  end
  for i = 1, count do
    groups[i] = nil
  end
  for i = 1, touchedCount do
    touched[i] = nil
  end
  count, touchedCount, whole, settled, wait, againAt, restTill = 0, 0, false, false, nil, nil, 0
end

local function Unlined()
  for line in pairs(lines) do
    lines[line] = nil
  end
end
Signal.On("screen hiding", function()
  Searches.Let()
  Unlined()
end)

function Searches.Read(rows, ask, caller)
  Searches.Stop()
  if not ask.kept then
    Searches.Let()
  end
  Unlined()
  local was = count
  count = ShoppingList.Searches(listed)
  for i = 1, math.max(count, was) do
    local id = i <= count and listed[i].searchId
    groups[i] = id and (held[id] or Section(id, listed[i].search)) or nil
  end
  for id in pairs(held) do
    held[id] = nil
  end
  if count > 0 then
    rows:Add(HEADING)
  end
  for i = 1, count do
    local g = groups[i]
    held[g.id], lines[g.row], lines[g.quiet], lines[g.more] = g, g, g, g
    g.due, g.again = g.due or g.again, false
    rows:Add(g.row)
    for j = 1, #g.rows do
      rows:Add(g.rows[j])
    end
  end
  shown = { rows = rows, sort = ask.sort, order = ask.order, caller = caller }
  turn(0)
  return count
end

-- ---------------------------------------------------------------- what the view asks of a row

function Searches.Item(row)
  return row % EACH
end

function Searches.Heading(row)
  return (row == HEADING or row == Searches.ITEMS) and row or nil
end

function Searches.Group(row)
  if type(row) == "number" then
    return row > EACH and math.floor(row / EACH) or nil
  end
  local g = lines[row] or row == HEADING and groups[1]   -- (the heading is of its first section: no line between them)
  return g and g.place or nil
end

function Searches.Span(row)
  local g = lines[row]
  if not g then
    return nil
  elseif row == g.row then
    return Colours.Marked(g.line, false, false, ShoppingList.HoldsShortSearch(g.id)), ICON
  end
  return g.said, nil
end

function Searches.Get(row, name)
  local g = lines[row]
  if not g then
    return nil
  elseif name == "what" then
    return "search"
  elseif name == "search" then
    return g.id
  elseif name == "name" then
    return g.line
  end
  return nil
end

function Searches.Beside(row)
  local g = lines[row]
  if not g then
    return nil
  end
  return nil, "Saved Search", g.line .. "\n\n" .. ABOUT
end

GM.MarketSearches = Searches
