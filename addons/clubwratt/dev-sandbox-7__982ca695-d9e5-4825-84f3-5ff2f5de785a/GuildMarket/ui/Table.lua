-- Table: rows and columns with a cursor. It keeps the rows a reading hands over as one flat list of the
-- feature's own row values, lays out a window of that list on a fixed set of row controls, and words a row only
-- when it comes into sight or is said to have changed, by calling each column's cell(row, place). It works no
-- figure out and makes nothing for a row that is not in sight.
--
--   Table.New({ screen = name, rows = n })   a table on the screen control of that name (its Headers, Rows and
--                                 Empty children, src/ui/Screen.xml), with n rows in sight
--   tbl:Columns(columns, place, marks)   the columns of a view (Views.Declare), the place handed to each cell,
--                                 and the view's marks on a row: marks.frame, marks.heading, marks.group and marks.span
--                                 (nil: none; ui/TableSections.lua says how a table falls into sections). The
--                                 columns are laid out across the row by ui/TableDraw.lua's rule (its Columns)
--   tbl:Sorted(columnId, order)   which header carries the mark of the order asked for ("up" or "down"). A
--                                 column with sorts = "text" also puts the rows in hand in that order by its
--                                 text, a sort the table makes itself, so the cursor stands at the top as
--                                 after a Begin with how.cursor "top"; every row handed over later takes its
--                                 place by its text
--   tbl:Begin(texts, how)         a new reading, and the handle a reading hands rows over through is returned
--                                 (rows:Add, :Place, :Remove, :Changed, :Land, :Final, :Live; see ui/Views.lua).
--                                 Its rows land whole (Landing, below). texts.reading shows while no row has
--                                 come, texts.empty when the reading is final with none; either may be a
--                                 function that returns the text, asked as the table is drawn with no row.
--                                 texts.counted(id, text) hears the reading's rows:Counted; texts.landed() hears
--                                 its rows:Final, once its rows have landed. how.cursor says where
--                                 the cursor stands once the rows land (Standing, below): "top" (the default),
--                                 "row" (on how.row) or "kept"
--   tbl:Step(n)                   the cursor n rows down, or up for less than 0; up from the first row is the
--                                 headers. True where it moved
--   tbl:Headers()                 the cursor onto the headers, the row it returns to kept, as a step up from the
--                                 first row puts it: the table's top stop, where a step down into the table from
--                                 the part above it lands (ui/Page.lua). False where the table has no columns
--   tbl:Side(n)                   on the headers: to the next column that sorts, right or left. True where moved
--   tbl:Jump("first" | "last")    the cursor to an end of the rows
--   tbl:Section(n)                the cursor to the first row of the next section (n over 0), or of its own
--                                 section, or already there, of the section before (n under 0), two rows down the
--                                 window (MARGIN), its heading above it; with no section that way, an end of the rows
--                                 (Jump), as the game's own lists do (its Installed add-ons: the triggers).
--                                 True where it moved
--   tbl:Row()                     the row under the cursor; nil on the headers, with no rows, or on a heading
--   tbl:Under()                   the row the cursor is on or will return to from the headers
--   tbl:Header()                  the id of the column whose header the cursor is on; nil on the rows
--   tbl:Left()                    how many rows stand below the cursor's; nil on the headers or with no rows
--   tbl:Count()                   how many rows it holds
--   tbl:Reading()                 true while the reading begun last is alive: it has not landed (rows:Final) and no
--                                 throw was caught since it began. Every step of a reading runs guarded (a job's
--                                 step, the engine's reading, a timer), so a reading whose step threw is caught
--                                 there and hands nothing more (src/work/Work.lua: "failed", nothing else of the
--                                 job runs). A second result, true, where it ended so, without landing
--   tbl:Focus(on)                 the cursor is on the table, or has left it for another part: off, no cursor
--                                 is drawn on its rows or headers
--   tbl:Heard(fn)                 fn(row, headerId) when what is under the cursor has changed, once a frame; both
--                                 nil while the cursor is off the table (Focus)
--   tbl:Stop()                    drops the reading, the rows and the frame's work, for the screen's hiding
--   tbl:Keep(on)                  on: the list on show, landed, is kept aside with where the cursor and the window
--                                 stand, for tbl:Return; false where there was none to keep. Off, or at the next
--                                 keep, the list kept goes. One list at most, and nothing copied: the table's store
--                                 and the shelf's trade places, as the table's store and its back do (Landing)
--   tbl:Return()                  the list kept takes the place of the rows, as it stood: its rows final, the cursor
--                                 and the window where they were, drawn at the next frame. Asked after Columns and
--                                 Sorted and before a beginning "kept", whose rows then land in its place. Its rows'
--                                 count; nil with none kept
--
-- Standing. Where the cursor and the window stand is the table's own. The player moves them (a step, a jump); a
-- beginning moves them where it says; keeping them inside the rows moves them; nothing else.
-- Whoever begins a table says where they stand:
--   "top"   on the first row, the window at the top of the table, heading rows and all (a sort, a filter)
--   "row"   on how.row, or the row the reading lands on (rows:Land), once it has come (a place opened on a row);
--           a place opened has the cursor on its rows, never on the headers it was left on before
--   "kept"  where they stand (the place asked again): the rows take the place of those on show under the
--           cursor and the window, the cursor on its row wherever that row now stands (Weaving), the window
--           moved only to show it; a table that came back shorter keeps them inside its rows. Asked while the
--           place still stands where its beginning said, before that reading has ended and before the player
--           has moved, it keeps that standing instead
-- "top" and "row" hold until the player moves the cursor, however the rows come; until the row sought has come,
-- the cursor stands as for "top". One function, Stand, puts them there at each drawing, so no row woven in above
-- between two drawings moves the window off what was asked.
--
-- Weaving. Rows placed or taken away, by a reading or a weave (a scan's page, a purchase, a sale), keep the row
-- under the cursor under it, on the same line of the window, wherever that row still stands: a row put or taken
-- above it moves the cursor and the window's first row with it; the cursor's own row moved goes with the cursor; a
-- place asked again ("kept") puts the cursor on that row in its new rows (James, 2026-12-12: "It would be really
-- nice if the cursor did stay on the one that we're currently looking at, if it remains in that list of deals")
-- and leaves the window where it stood, moved only as far as showing that row needs (James, 2026-12-13, of a scan's
-- end on the Scans: "I don't think that we should also scroll the page").
-- Where the row itself goes, the cursor keeps its place and whatever row now stands there is under it (his rule of
-- 2026-12-09: "when you buy something or something disappears, your cursor stays on the same index in the page").
-- A table grown shorter than the cursor's place has it on its last row. A beginning "top" or "row" stands as it
-- said until the player moves (Stand).
--
-- Landing. A list lands whole, as the game's own lists show a list once its data is built (ZO_ScrollList_Commit,
-- libraries/zo_templates/scrolltemplates.lua): every reading's rows are gathered apart and take the place of the
-- rows on show at rows:Final, in one drawing, the columns placed in that drawing from the rows then in sight
-- (ui/TableWidths.lua), before any of them is shown. Until then what is on show stands: the rows before (a sort,
-- a filter, the place asked again), the list a place kept, put back as it stood at its return (Return), or, at a
-- change of place, the place before as it was drawn, untouched, so a change of tab lands in one go. A reading that outlasts WAIT_MS (rows:Final not come; "kept" waits for ever, the
-- rows on show being the place's own) lets its rows come as they are handed from then on, marked as not final,
-- and its view is laid at once with its reading text where none has come.
--
-- Drawing (ui/TableDraw.lua paints it). A change marks the table; one handler at the next frame draws it and is
-- gone (Controls.Soon), so a reading that hands over a hundred rows in a step is drawn once, and a still table
-- costs nothing a frame. A row drawn before rows:Final() (a reading past WAIT_MS) is dimmed: its order is not final. Lines under "ui",
-- so an export says how the console's table stood: the first drawing of a view's columns writes how they were
-- laid out (TableDraw.Laid: their span and any header whose words do not fit); the drawing after a sort's last rows (the Final of a
-- reading begun "top", or a sort by text) writes the row the cursor is on and the window's first row; the drawing
-- after a place asked again took its rows writes where the cursor and the window's first row stood before and
-- after, only where either moved.
--
-- Headings and groups (ui/TableSections.lua). A heading row is drawn as the headers are, in the gold the game's
-- gamepad lists give a section heading, upper case. The cursor passes over a heading row: a step, a jump, a landing or a row taken away leaves it
-- on the nearest row that is none, and the heading just above the window's first row is kept in sight. A view's
-- groups are divided by a line along the top of a group's first row; once a reading's rows are final, one line
-- for the export says where the groups and lines stand, where that changed.
local GM = GuildMarket
local Guard = GM.Guard
local Log = GM.Log
local Controls = GM.Controls
local TableDraw = GM.TableDraw
local Sections = GM.TableSections
local Shelf = GM.TableShelf
local Clear = Shelf.Clear
local Order = GM.Order       -- used only for a column sorted by its text
local Events = GM.Events
local Clock = GM.Clock

local Table = {}
Table.__index = Table

local Rows = {}
Rows.__index = Rows

local CELLS = 10
-- How long the rows on show stand for a reading's (Landing, above). His console's readings end 85 to 434 ms after
-- the ask (console.log 63336-63811: the Market's 83 to 107 rows, its first reading after a reload included; the
-- Trades' 642 rows, 63763) and land whole within it; the Scans' first after a reload takes 2.1 to 2.7 s (63546 and
-- 49575 to 59852) and shows its rows as they come, its columns then placed again, which the line counts (Laid).
local WAIT_MS = 500
-- A list that lands this long after the ask writes one line (U20): the Market's 0.3 to 0.4 s on screen (median 272
-- ms to its last row) is what the owner felt as a delay (James, 2026-12-13: "switching to the market is a bit delayed").
local SLOW_MS = 150

local Waited

local function Mark(self)
  if not self.pending then
    self.pending = Controls.Soon(self.rowsControl, "the table's drawing", self.draw)
  end
end

-- ---------------------------------------------------------------- headings and the order by text

local HeadingOf, Rest = Sections.Heading, Sections.Rest

-- The line that says a sort by a column's text failed: the column, and the rows left in the order they came.
local function Unsorted(self, rows, more)
  Log.Add("ui U14", "the table at %s, sorted by its column %s: its text failed on a row and is asked no more in this "
    .. "sort; %s row(s) keep the order they came in%s", tostring(self.place and self.place.name), self.byText.id,
    rows, more and ", and so will the rows still to come" or "")
end

-- The text a row is put in order by, under a column sorted by its text. A failure of one kind costs once: once
-- the column's text has failed in this sort (`unsorted`, the rows left since) it is asked no more, every row's
-- key is "" and the rows keep the order they came in, until a sort begins anew (ByText).
local function KeyOf(self, row)
  if self.unsorted then
    self.unsorted = self.unsorted + 1
    return ""
  end
  local ran, text = Guard.Call("the text a row is sorted by", self.byText.text, row, self.place)
  if ran then
    return type(text) == "string" and text or ""
  end
  self.unsorted = 1
  if not self.keying then
    Unsorted(self, 1, true)
  end
  return ""
end

-- Puts the rows of a store (the table's own, or the back's: below) in order by the text of the sorting column;
-- where the text failed, leaves them in the order they came.
local function ByText(self, s, order)
  local list, n = s.list, s.count
  if not s.keys then
    if s == self then
      self.unsorted = nil          -- a sort begins: its column is asked again
    end
    local was = self.unsorted
    s.keys = {}
    self.keying = true
    for i = 1, n do
      s.keys[i] = KeyOf(self, list[i])
    end
    self.keying = nil
    if self.unsorted and not was then
      Unsorted(self, self.unsorted, true)
    end
  end
  if not self.unsorted then
    Order.Sort(list, s.keys, n, order == "down", self.order, self.scratch)
  end
end

function Table.New(options)
  local screen = Controls.Named(options.screen)
  local self = setmetatable({
    visible = options.rows, rowsControl = screen:GetNamedChild("Rows"), headers = screen:GetNamedChild("Headers"),
    empty = screen:GetNamedChild("Empty"), slots = {}, headerLabels = {}, marked = nil, headersMoved = false,
    columns = {}, columnCount = 0, place = nil, list = {}, count = 0, top = 1, cursor = 0, onHeaders = false,
    headerAt = 1, final = false, ask = 0, aim = "top", seek = nil, landed = false, moved = false, texts = nil,
    sortColumn = nil, sortOrder = nil, heard = nil, toldRow = nil, toldHeader = nil, toldAsk = nil, sorted = false,
    pending = nil, headersStale = true, rowHeight = 0, unfocused = false, ended = false, lay = false, arrived = false, seen = false, moves = 0, handed = 0,
    frameOf = nil, headingOf = nil, groupOf = nil, groupsTold = nil, iconAt = nil, byText = nil, keys = nil, order = {}, scratch = {},
    back = { list = {}, keys = nil, count = 0 }, shelf = { list = {}, keys = nil, count = 0, cursor = 0, top = 1 }, into = nil, swapped = nil, widths = {}, needs = {}, lefts = {}, wants = {}, fill = 1, relay = false, fresh = false, renew = false, laid = false, lack = 0, markTold = false,
    fadeTop = nil, fadeBottom = nil, fadeTold = false, thrown = 0, barCount = nil, barTop = nil, barThumb = 0, barDown = 0,
  }, Table)
  self.into = self
  self.rowCursor = self.rowsControl:GetNamedChild("Cursor")
  self.scrollBar = screen:GetNamedChild("ScrollBar")
  self.thumb = self.scrollBar:GetNamedChild("Thumb")
  self.thumb:SetTextureCoords(0, 1, 0.5, 0.5)     -- the game's thumb: its texture's middle line (TableDraw's Bar)
  self.arrow, self.headerBox, self.measure = self.headers:GetNamedChild("Arrow"), self.headers:GetNamedChild("Box"), self.headers:GetNamedChild("Measure")
  for c = 1, CELLS do
    self.headerLabels[c] = self.headers:GetNamedChild("H" .. c)
  end
  for i = 1, self.visible do
    local control = Controls.Make("$(parent)Row" .. i, self.rowsControl, "GuildMarket_Row")
    control:SetHidden(true)
    local slot = { control = control, cells = {}, words = {}, wide = {}, aligned = {}, why = {}, row = nil, shown = false, stale = false, final = nil, line = 0,
      parts = { frame = control:GetNamedChild("Frame"), icon = control:GetNamedChild("Icon"),
        heading = control:GetNamedChild("Heading"), line = control:GetNamedChild("Line"), span = control:GetNamedChild("Span") }, shows = {} }
    Controls.Color(slot.parts.heading, "normal")   -- the game's gold of a list's section heading
    for c = 1, CELLS do
      slot.cells[c] = control:GetNamedChild("Cell" .. c)
    end
    self.slots[i] = slot
    self.rowHeight = control:GetHeight()
  end
  self.draw = function()
    self:Draw()
  end
  self.wait, self.waited = Events.Timer("the table's wait at " .. options.screen, function()
    Waited(self)
  end)
  return self
end

-- The rows go, and the cursor and the window with them.
local function Empty(self)
  Clear(self)
  self.top, self.cursor, self.final = 1, 0, false
end

-- A view's columns: the rows of the view before go first (nothing of a view is asked about another's rows: a sort
-- by text set next would ask its text of them). The columns are laid on the controls in the drawing where the
-- view's first list lands (Landing); until then the place before stands as drawn, unless the screen is out of
-- sight (a showing begins), where nothing of a showing before is left to stand.
function Table:Columns(columns, place, marks)
  Empty(self)
  Clear(self.back)
  self.into, self.fresh, self.lay, self.arrived = self, true, true, false
  if self.rowsControl:IsControlHidden() then
    TableDraw.Blank(self)
  end
  self.columns, self.columnCount, self.place = columns, #columns, place
  self.frameOf, self.headingOf, self.groupOf = marks and marks.frame, marks and marks.heading, marks and marks.group
  self.spanOf = marks and marks.span
  self.groupsTold = nil
  self.iconAt, self.byText, self.keys, self.back.keys = nil, nil, nil, nil
  for c = 1, self.columnCount do
    if columns[c].kind == "icon" then
      self.iconAt = c
    end
  end
  self.headersStale, self.headerAt = true, 1
  for c = self.columnCount, 1, -1 do
    if columns[c].sorts then
      self.headerAt = c
    end
  end
  Mark(self)
end

-- ---------------------------------------------------------------- where the cursor stands (Standing, above)

-- Takes what the beginning of a table said about where the cursor stands: "top", "row" (on `row`) or "kept". A
-- place asked again while it still stands where its beginning said (that reading not ended, the player not moved)
-- keeps that standing.
local function Aim(self, cursor, row)
  if cursor ~= "top" and cursor ~= "row" and cursor ~= "kept" then
    error("the table has no standing of the cursor named " .. tostring(cursor), 3)
  end
  if cursor == "kept" and not (self.ended or self.moved) then
    return
  end
  self.aim, self.moved, self.landed, self.sorted = cursor, false, false, false
  self.seek = cursor == "row" and row or nil
  self.onHeaders = self.onHeaders and cursor ~= "row"
end

-- A store of rows is the table itself (the rows on show) or its back (a place asked again gathers its rows there
-- until they are whole): each holds list, keys (under a column sorted by its text) and count.
local function Index(s, row)
  local list = s.list
  for i = 1, s.count do
    if list[i] == row then
      return i
    end
  end
  return nil
end

-- Puts the cursor on the row sought, where it is there and the player has not moved the cursor.
local function Land(self)
  if self.seek ~= nil and not self.moved then
    local at = Index(self, self.seek)
    if at then
      self.cursor, self.landed = at, true
    end
  end
end

-- The cursor and the window where a beginning "top" or "row" said, until the player moves the cursor: on the
-- row sought once it has landed there (the weaving keeps it on that row); else on the first row, the window at the
-- top. "kept" leaves them where they stand, and so does every beginning while its rows gather apart: the rows on
-- show hold still until the new list takes their place (Landing). Clamp then takes the cursor past a heading, into
-- the rows and into the window.
local function Stand(self)
  if self.landed and not (self.moved or self.ended) then
    Land(self)
  elseif self.aim ~= "kept" and self.into == self and not (self.moved or self.landed) then
    self.cursor, self.top = 1, 1
  end
end

-- The rows the window keeps between the cursor and an edge with rows beyond, so the cursor never stands on the fade
-- there (ui/TableDraw.lua's Fade: 64, more than a row's 52): the game's lists keep their selection 150 off an edge
-- (libraries/zo_templates/scrolltemplates.lua:11), about three rows of 52; two keep more of 13 in use. Kept as his
-- step nears an edge (Margin), and wherever the table itself moves the window to show the cursor (Clamp, Section); a
-- reading, a weave or a page read again with the cursor in the window leaves the window where it stands (Weaving).
local MARGIN = 2

-- Keeps the window on the cursor and inside the rows; where it must move to show the cursor, MARGIN rows from the edge.
local function Clamp(self)
  if self.cursor > self.count then
    self.cursor = self.count
  end
  if self.cursor < 1 and self.count > 0 then
    self.cursor = 1
  end
  if self.headingOf and self.cursor > 0 then
    local at = Rest(self, self.cursor, 1)
    local up = at == 0 and Rest(self, self.cursor, -1) or 0
    self.cursor = at > 0 and at or up > 0 and up or self.cursor
  end
  local last = self.count - self.visible + 1
  if self.top > last then
    self.top = last
  end
  if self.cursor > 0 and self.top > self.cursor then
    self.top = math.max(self.cursor - MARGIN, 1)
  end
  if self.cursor > self.top + self.visible - 1 then
    self.top = math.max(self.cursor - self.visible + 1, math.min(self.cursor - self.visible + 1 + MARGIN, last))
  end
  if self.top < 1 then
    self.top = 1
  end
  -- The heading just above the window's first row stays in sight while the cursor is on that first row.
  if self.top > 1 and self.cursor == self.top and HeadingOf(self, self.list[self.top - 1]) then
    self.top = self.top - 1
  end
end

function Table:Sorted(columnId, order)
  self.sortColumn, self.sortOrder, self.headersStale = columnId, order, true
  local column = nil
  for c = 1, self.columnCount do
    if self.columns[c].id == columnId and self.columns[c].sorts == "text" then
      column = self.columns[c]
    end
  end
  if column ~= self.byText then
    self.keys, self.back.keys = nil, nil
  end
  self.byText = column
  if column then
    ByText(self, self, order)
    ByText(self, self.back, order)
    Aim(self, "top")
    self.sorted, self.fresh = self.count > 0, true   -- a new list: widths anew (TableWidths)
  end
  Mark(self)
end

function Table:Heard(fn) self.heard = fn end

function Table:Focus(on)
  self.unfocused = on ~= true
  Mark(self)
end

local function Restale(self)
  for i = 1, self.visible do
    self.slots[i].stale = true       -- (a row that comes again is worded again: its figures may have moved)
  end
end

-- The rows gathered take the place of the rows on show (Landing): a new list's widths anew (TableWidths), the place
-- asked again keeps them. Where the cursor and the window stood before the place asked again is kept for the
-- drawing's line.
local function Swap(self)
  local back = self.back
  local under = self.aim == "kept" and self.cursor > 0 and self.list[self.cursor] or nil
  if self.aim == "kept" then
    self.swapped = self.swapped or { cursor = self.cursor, top = self.top, count = self.count }
  end
  self.list, back.list = back.list, self.list
  self.keys, back.keys = back.keys, self.keys
  self.count, back.count = back.count, self.count
  Clear(back)
  self.into, self.fresh, self.arrived = self, self.fresh or self.renew, true
  if under ~= nil and self.same then
    under = self.same(under)          -- (what it is numbered in the new rows; nothing: it is none of them)
  end
  self.same = nil
  local at = under ~= nil and Index(self, under)
  if at then                          -- (the row under the cursor stands in the new rows: the cursor stays on it, the
    self.cursor = at                  -- window where it stood, moved by Clamp only as far as showing it needs)
  end
  Restale(self)
end

function Table:Begin(texts, how)
  Aim(self, how and how.cursor or "top", how and how.row)
  self.ask, self.ended, self.thrown = self.ask + 1, false, Guard.Thrown()
  self.texts, self.same = texts or {}, nil
  Clear(self.back)
  self.into, self.renew, self.began, self.handed = self.back, self.aim ~= "kept", Clock.Ms(), 0
  self.back.keys = self.byText and (self.back.keys or {}) or nil
  if self.renew then
    self.wait(WAIT_MS)
  else
    self.waited()
  end
  Mark(self)
  return setmetatable({ of = self, ask = self.ask }, Rows)
end

-- WAIT_MS since a reading began and its rows not yet whole: the rows so far land, marked as not final, and the
-- rest come as they are handed. Told by the timer at a frame, or by a row handed late (Due), whichever is first:
-- a frame of a long reading can itself outlast the wait.
function Waited(self)
  if self.into ~= self then
    Swap(self)
    self.final = false
    Mark(self)
  end
end

-- The list on show kept aside, or put back (ui/TableShelf.lua).
function Table:Keep(on)
  Clear(self.shelf)
  -- (landed; or the whole list on show, put back or asked again, while the reading behind it has not landed)
  local whole = self.ended and self.into == self or self.aim == "kept" and self.into == self.back
  if not (on and whole and self.final and self.count > 0) then
    return false
  end
  return Shelf.Keep(self)
end

function Table:Return()
  if self.shelf.count == 0 then
    return nil
  end
  Shelf.Return(self)
  self.final, self.ended, self.arrived, self.aim, self.moved = true, true, true, "kept", false
  Mark(self)
  return self.count
end

function Table:Stop()
  self.waited()
  self.ask = self.ask + 1
  Shelf.Let(self)
  if self.pending then
    self.pending()
    self.pending = nil
  end
end

function Table:Count()
  return self.count
end

function Table:Left() return not self.onHeaders and self.cursor > 0 and self.count - self.cursor or nil end

function Table:Reading()
  if self.ended then
    return false, false
  end
  local died = Guard.Thrown() ~= self.thrown
  return not died, died
end

function Table:Row()
  if self.onHeaders or self.cursor < 1 then
    return nil
  end
  return self:Under()
end

function Table:Under()
  local row = self.cursor > 0 and self.list[self.cursor] or nil
  if HeadingOf(self, row) then
    return nil
  end
  return row
end

function Table:Header()
  local column = self.onHeaders and self.columns[self.headerAt]
  return column and column.id or nil
end

-- A row comes in at `at` of a store; the cursor and the window keep their places (Weaving).
-- The cursor and the window `by` rows down (up for less than 0), with the row under the cursor (Weaving).
local function Follow(s, by)
  s.cursor, s.top = s.cursor + by, math.max(1, s.top + by)
end

-- A row put at `at` of a store; on the table itself at or above the cursor, the cursor and the window follow the
-- row under it (Weaving).
local function Put(s, row, at, key)
  table.insert(s.list, at, row)
  if s.keys then
    table.insert(s.keys, at, key)
  end
  s.count = s.count + 1
  if s.cursor and s.cursor > 0 and at <= s.cursor then
    Follow(s, 1)
  end
end

-- The row at `at` of a store goes; on the table itself above the cursor, the cursor and the window follow the row
-- under it; the cursor's own row gone, they keep their places (Weaving).
local function Take(s, at)
  table.remove(s.list, at)
  if s.keys then
    table.remove(s.keys, at)
  end
  s.count = s.count - 1
  if s.cursor and at < s.cursor then
    Follow(s, -1)
  end
end

local function Margin(self, n)
  if n > 0 and self.cursor > self.top + self.visible - 1 - MARGIN then
    self.top = math.max(self.top, math.min(self.cursor - self.visible + 1 + MARGIN, self.count - self.visible + 1))
  elseif n < 0 and self.cursor < self.top + MARGIN then
    self.top = math.min(self.top, math.max(self.cursor - MARGIN, 1))
  end
end

-- Coming down onto the table from above moves no row: a beginning's standing of the rows holds (Standing).
function Table:Headers()
  self.onHeaders = self.columnCount > 0
  Mark(self)
  return self.onHeaders
end

-- A step is the player's move only where it moved the cursor: a press that moves nothing (at an end, over no rows,
-- or before the view's first list has landed, the place before still standing) leaves a beginning's standing as
-- it was, the row sought included.
function Table:Step(n)
  if self.lay then
    return false
  elseif self.onHeaders then
    if n > 0 and self.count > 0 then
      self.onHeaders, self.moved = false, true
      Mark(self)
      return true
    end
    return false
  end
  if n < 0 and self.cursor <= math.max(1, Rest(self, 1, 1)) and self:Headers() then
    self.moved = true
    return true
  end
  local to = Rest(self, math.max(1, math.min(self.count, self.cursor + n)), n > 0 and 1 or -1)
  if to == 0 or to == self.cursor or self.count == 0 then
    return false
  end
  self.cursor, self.moved = to, true
  Clamp(self)
  Margin(self, n)
  Clamp(self)
  Mark(self)
  return true
end

function Table:Side(n)
  if not self.onHeaders then
    return false
  end
  local step = n > 0 and 1 or -1
  local at = self.headerAt + step
  while self.columns[at] and not self.columns[at].sorts do
    at = at + step
  end
  if not self.columns[at] then
    return false
  end
  self.headerAt = at
  Mark(self)
  return true
end

function Table:Jump(where)
  if self.count == 0 then
    return false
  end
  self.moved, self.onHeaders = true, false
  if where == "last" then
    self.cursor = math.max(1, Rest(self, self.count, -1))
  else
    self.cursor = 1
  end
  Clamp(self)
  Mark(self)
  return true
end

function Table:Section(n)
  local divided = self.count > 0 and (self.headingOf or self.groupOf)
  local to = divided and Sections.Next(self, self.onHeaders and 0 or self.cursor, n > 0 and 1 or -1) or 0
  if to == 0 then
    return self:Jump(n > 0 and "last" or "first")
  end
  local was = not self.onHeaders and self.cursor
  self.moved, self.onHeaders = true, false
  self.cursor, self.top = to, math.max(1, to - MARGIN)   -- its heading or line in sight above, off the fade
  Clamp(self)
  Mark(self)
  return self.cursor ~= was
end

-- ---------------------------------------------------------------- the reading's handle

-- A row handed past the wait: the reading's rows come as they are handed from here (Waited). The clock (an engine
-- call) is read at a reading's first row and then once in LOOK rows handed, not for each: the Trades' 642 rows in
-- 85 ms (console.log 63763) are some 130 a frame, so a wait passed inside a frame is told within a quarter of that
-- frame's rows; the timer tells it at the frame's start.
local LOOK = 32

local function Due(tbl)
  if tbl.into ~= tbl and tbl.renew then
    tbl.handed = tbl.handed + 1
    if tbl.handed % LOOK == 1 and Clock.Ms() - tbl.began >= WAIT_MS then
      Waited(tbl)
    end
  end
end

-- What a row on show is numbered among this reading's rows: fn(row) -> row or nothing. For a view whose numbers stand for
-- places in a list that has changed since; told before the rows land, asked as they do.
function Rows:Same(fn)
  if self.of.ask == self.ask then
    self.of.same = fn
  end
end

function Rows:Live()
  return self.of.ask == self.ask
end

function Rows:Add(row)
  local tbl = self.of
  if tbl.ask == self.ask and row ~= nil then
    Due(tbl)
    local s = tbl.into
    if tbl.byText then
      local key = KeyOf(tbl, row)
      Put(s, row, Order.At(s.keys, s.count, key, tbl.sortOrder == "down"), key)
    else
      s.count = s.count + 1
      s.list[s.count] = row
    end
    if tbl.seek == row then
      Land(tbl)
    end
    if s == tbl then
      Mark(tbl)
    end
  end
end

function Rows:Place(row, position)
  local tbl = self.of
  if tbl.ask ~= self.ask or row == nil then
    return
  end
  Due(tbl)
  local s = tbl.into
  local was = Index(s, row)
  local own = was ~= nil and s == tbl and was == tbl.cursor     -- (the cursor's own row moves: the cursor with it)
  local cursor, top = s.cursor, s.top
  if was then
    Take(s, was)
  end
  local key = tbl.byText and KeyOf(tbl, row)
  local at = key and Order.At(s.keys, s.count, key, tbl.sortOrder == "down") or math.max(1, math.min(s.count + 1, position))
  Put(s, row, at, key)
  if was and not own and s.cursor == cursor then
    s.top = top                       -- (moved on one side of the cursor: the window stands, at the first row too)
  end
  if own then
    Follow(tbl, at - tbl.cursor)
  end
  if tbl.seek == row then
    Land(tbl)
  end
  if s == tbl then
    Clamp(tbl)
    Mark(tbl)
  end
end

function Rows:Remove(row)
  local tbl = self.of
  local s = tbl.ask == self.ask and tbl.into
  local at = s and Index(s, row)
  if at then
    Take(s, at)
    if s == tbl then
      Clamp(tbl)
      Mark(tbl)
    end
  end
end

function Rows:Changed(row)
  local tbl = self.of
  if tbl.ask ~= self.ask or tbl.into ~= tbl then
    return
  end
  for i = 1, tbl.visible do
    local slot = tbl.slots[i]
    if slot.shown and slot.row == row then
      slot.stale = true
      Mark(tbl)
    end
  end
end

function Rows:Land(row)
  local tbl = self.of
  if tbl.ask == self.ask and tbl.aim ~= "kept" and not tbl.moved then
    tbl.seek, tbl.landed = row, false
    Land(tbl)
    Mark(tbl)
  end
end

function Rows:Counted(id, text)
  local tbl = self.of
  if tbl.ask == self.ask and tbl.texts.counted then
    tbl.texts.counted(id, text)
  end
end

function Rows:Final()
  local tbl = self.of
  if tbl.ask == self.ask and not tbl.ended then
    tbl.waited()
    if tbl.into ~= tbl then
      Swap(tbl)
    end
    Land(tbl)                          -- the row sought, where the reading's last rows put it (Weaving)
    tbl.final, tbl.ended = true, true
    tbl.sorted = tbl.aim == "top"
    local ms = Clock.Ms() - tbl.began
    if ms >= SLOW_MS then
      Log.Add("ui U20", "the table at %s landed its %.0f rows %.0f ms after the ask (%s)",
        tostring(tbl.place and tbl.place.name), tbl.count, ms, tbl.aim)
    end
    Sections.Told(tbl)
    Mark(tbl)
    if tbl.texts.landed then
      tbl.texts.landed()
    end
  end
end

-- ---------------------------------------------------------------- drawing (ui/TableDraw.lua)

local function Tell(self)
  local row, header = nil, nil      -- nothing of the table's is under the cursor while it is on another part
  if not self.unfocused then
    row, header = self:Row(), self:Header()
  end
  local changed = self.cursorChanged and row ~= nil
  self.cursorChanged = false
  -- (a place asked again with the same row under the cursor tells nothing: what is beside it stays as it is, its
  -- tooltip not laid anew at its top: James, 2026-12-12)
  if changed or row ~= self.toldRow or header ~= self.toldHeader or (self.toldAsk ~= self.ask and self.aim ~= "kept") then
    self.toldRow, self.toldHeader, self.toldAsk = row, header, self.ask
    if self.heard then
      Guard.Call("the table's cursor", self.heard, row, header, changed)
    end
  end
end

function Table:Draw()
  self.pending = nil
  if self.lay then
    if self.into ~= self and not self.arrived then
      return                           -- the place before stands until this view's first list lands (Landing)
    end
    TableDraw.Lay(self)
  end
  Stand(self)
  Clamp(self)
  TableDraw.Paint(self)
  if self.laid then
    TableDraw.Laid(self)
  end
  Tell(self)
  TableDraw.Told(self)
end

GM.Table = Table
