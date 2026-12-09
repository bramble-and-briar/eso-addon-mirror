-- Table: rows and columns with a cursor. It keeps the rows a reading hands over as one flat list of the
-- feature's own row values, lays out a window of that list on a fixed set of row controls, and words a row only
-- when it comes into sight or is said to have changed, by calling each column's cell(row, place). It works no
-- figure out and makes nothing for a row that is not in sight.
--
--   Table.New({ screen = name, rows = n })   a table on the screen control of that name (its Headers, Rows and
--                                 Empty children, src/ui/Screen.xml), with n rows in sight
--   tbl:Columns(columns, place, marks)   the columns of a view (Views.Declare), the place handed to each cell,
--                                 and the view's marks on a row: marks.frame and marks.heading (nil: none)
--   tbl:Sorted(columnId, order)   which header carries the mark of the order asked for ("up" or "down"). A
--                                 column with sorts = "text" also puts the rows in hand in that order by its
--                                 text, and every row handed over later takes its place by its text
--   tbl:Seek(row)                 where the cursor lands in the next reading, once that row has come (nil: on
--                                 the first row). With no Seek, a new reading looks for the row the cursor was on
--   tbl:Begin(texts)              a new reading: the rows go, and the handle a reading hands rows over through
--                                 is returned (rows:Add, :Place, :Remove, :Changed, :Land, :Final, :Live; see
--                                 ui/Views.lua). texts.reading shows while no row has come, texts.empty when
--                                 the reading is final with none; either may be a function that returns the
--                                 text, asked as the table is drawn with no row. texts.counted(id, text) hears
--                                 the reading's rows:Counted
--   tbl:Step(n)                   the cursor n rows down, or up for less than 0; up from the first row is the
--                                 headers. True where it moved
--   tbl:Side(n)                   on the headers: to the next column that sorts, right or left. True where moved
--   tbl:Jump("first" | "last")    the cursor to an end of the rows
--   tbl:Row()                     the row under the cursor; nil on the headers, with no rows, or on a heading
--   tbl:Under()                   the row the cursor is on or will return to from the headers
--   tbl:Header()                  the id of the column whose header the cursor is on; nil on the rows
--   tbl:Count()                   how many rows it holds
--   tbl:Focus(on)                 the cursor is on the table, or has left it for another part: off, no cursor
--                                 is drawn on its rows or headers
--   tbl:Heard(fn)                 fn(row, headerId) when what is under the cursor has changed, once a frame
--   tbl:Stop()                    drops the reading and the frame's work, for the screen's hiding
--
-- Weaving. A row placed or taken away above the cursor moves the cursor's place and the window's with it, so
-- the row under the cursor and the rows around it stay where the player sees them. The cursor follows its own
-- row when that row moves, and takes the neighbour when its row is taken away.
--
-- Drawing. The row controls are recycled as the window moves, so a scroll words only the row that came into
-- sight. A change marks the table; one handler at the next frame draws it and is gone (Controls.Soon), so a
-- reading that hands over a hundred rows in a step is drawn once, and a still table costs nothing a frame.
-- Until rows:Final() every row is drawn dimmed: its order is not final.
--
-- Marks. A row's frame, its icon and whether it is a heading are asked as the row is worded, and set on its
-- control only where they differ from what the control shows; the frame and the icon are children of the row's
-- control, so they move with it. The cursor passes over a heading: a step, a jump, a landing or a row taken away
-- leaves it on the nearest row that is none, and the heading just above the window's first row is kept in sight.
local GM = GuildMarket
local Guard = GM.Guard
local Controls = GM.Controls
local Order = GM.Order       -- used only for a column sorted by its text

local Table = {}
Table.__index = Table

local Rows = {}
Rows.__index = Rows

local CELLS = 10
local DIM = 0.55            -- a row's alpha while the order is not final
local DOWN = " |t24:24:EsoUI/Art/Miscellaneous/list_sortHeader_icon_sortDown.dds|t"
local UP = " |t24:24:EsoUI/Art/Miscellaneous/list_sortHeader_icon_sortUp.dds|t"

local function Mark(self)
  if not self.pending then
    self.pending = Controls.Soon(self.rowsControl, "the table's drawing", self.draw)
  end
end

-- ---------------------------------------------------------------- headings and the order by text

-- The heading's words of a row, nil for a row that is none (and for every row of a view with no headings).
local function HeadingOf(self, row)
  if not self.headingOf or row == nil then
    return nil
  end
  local ran, text = Guard.Call("a heading of the table", self.headingOf, row, self.place)
  return ran and text or nil
end

-- The first place at or past `at`, going `dir`, whose row is no heading; 0 where there is none.
local function Rest(self, at, dir)
  while at >= 1 and at <= self.count do
    if not HeadingOf(self, self.list[at]) then
      return at
    end
    at = at + dir
  end
  return 0
end

-- The text a row is put in order by, under a column sorted by its text.
local function KeyOf(self, row)
  local ran, text = Guard.Call("the text a row is sorted by", self.byText.text, row, self.place)
  return ran and type(text) == "string" and text or ""
end

-- Puts the rows in hand in order by the text of the sorting column; the cursor's row keeps its line.
local function ByText(self, order)
  local list, n = self.list, self.count
  if not self.keys then
    self.keys = {}
    for i = 1, n do
      self.keys[i] = KeyOf(self, list[i])
    end
  end
  local under, line = self.cursor > 0 and list[self.cursor] or nil, self.cursor - self.top
  Order.Sort(list, self.keys, n, order == "down", self.order, self.scratch)
  for i = 1, n do
    if under ~= nil and list[i] == under then
      self.cursor, self.top = i, i - line
    end
  end
end

-- The row's marks: each part of the row control set only where what it shows differs.
local FRAMES = { gold = { 1, 0.84, 0.25, 1 } }    -- a frame's name -> its edge colour (gold: the deal colour)

local function EdgeColor(part, color) part:SetEdgeColor(color[1], color[2], color[3], color[4]) end
local function Texture(part, path) part:SetTexture(path) end
local function Words(part, text) part:SetText(text) end

local function Show(slot, name, value, set)
  local was = slot.shows[name]
  if value ~= was then
    local part = slot.parts[name]
    if value ~= nil then
      set(part, value)
    end
    if (value == nil) ~= (was == nil) then
      part:SetHidden(value == nil)
    end
    slot.shows[name] = value
  end
end

-- The frame's colour of a row; a name the table has no frame of is thrown.
local function FrameOf(frameOf, row, place)
  local name = frameOf(row, place)
  return name and (FRAMES[name] or error("the table has no frame named " .. tostring(name), 0)) or nil
end

function Table.New(options)
  local screen = Controls.Named(options.screen)
  local self = setmetatable({
    visible = options.rows, rowsControl = screen:GetNamedChild("Rows"), headers = screen:GetNamedChild("Headers"),
    empty = screen:GetNamedChild("Empty"), slots = {}, headerLabels = {},
    columns = {}, columnCount = 0, place = nil, list = {}, count = 0, top = 1, cursor = 0, onHeaders = false,
    headerAt = 1, final = false, ask = 0, seek = nil, sought = false, moved = false, texts = nil,
    sortColumn = nil, sortOrder = nil, heard = nil, toldRow = nil, toldHeader = nil, toldAsk = nil,
    pending = nil, headersStale = true, rowHeight = 0, unfocused = false,
    frameOf = nil, headingOf = nil, iconAt = nil, byText = nil, keys = nil, order = {}, scratch = {},
  }, Table)
  self.rowCursor = self.rowsControl:GetNamedChild("Cursor")
  self.headerCursor = self.headers:GetNamedChild("Cursor")
  for c = 1, CELLS do
    self.headerLabels[c] = self.headers:GetNamedChild("H" .. c)
  end
  for i = 1, self.visible do
    local control = Controls.Make("$(parent)Row" .. i, self.rowsControl, "GuildMarket_Row")
    control:SetHidden(true)
    local slot = { control = control, cells = {}, row = nil, shown = false, stale = false, final = nil, line = 0,
      parts = { frame = control:GetNamedChild("Frame"), icon = control:GetNamedChild("Icon"),
        heading = control:GetNamedChild("Heading") }, shows = {} }
    Controls.Color(slot.parts.heading, "dim")
    for c = 1, CELLS do
      slot.cells[c] = control:GetNamedChild("Cell" .. c)
    end
    self.slots[i] = slot
    self.rowHeight = control:GetHeight()
  end
  self.draw = function()
    self:Draw()
  end
  return self
end

function Table:Columns(columns, place, marks)
  self.columns, self.columnCount, self.place = columns, #columns, place
  self.frameOf, self.headingOf = marks and marks.frame, marks and marks.heading
  self.iconAt, self.byText, self.keys = nil, nil, nil
  for c = 1, CELLS do
    local column = columns[c]
    local right = column and column.align ~= "left"
    if column and column.kind == "icon" then
      self.iconAt = c
    end
    for i = 1, self.visible do
      local cell = self.slots[i].cells[c]
      cell:SetHidden(column == nil)
      if column then
        cell:SetWidth(column.width)
        cell:SetHorizontalAlignment(right and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
      end
    end
    local header = self.headerLabels[c]
    header:SetHidden(column == nil)
    if column then
      header:SetWidth(column.width)
      header:SetHorizontalAlignment(right and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
    end
  end
  for i = 1, self.visible do
    local slot = self.slots[i]
    slot.stale = true
    if self.iconAt then
      slot.cells[self.iconAt]:SetText("")
      slot.parts.icon:ClearAnchors()
      slot.parts.icon:SetAnchor(LEFT, slot.cells[self.iconAt], LEFT, 0, 0)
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

function Table:Sorted(columnId, order)
  self.sortColumn, self.sortOrder, self.headersStale = columnId, order, true
  local column = nil
  for c = 1, self.columnCount do
    if self.columns[c].id == columnId and self.columns[c].sorts == "text" then
      column = self.columns[c]
    end
  end
  if column ~= self.byText then
    self.keys = nil
  end
  self.byText = column
  if column then
    ByText(self, order)
  end
  Mark(self)
end

function Table:Seek(row)
  self.seek, self.sought, self.moved = row, true, false
end

function Table:Heard(fn)
  self.heard = fn
end

function Table:Focus(on)
  self.unfocused = on ~= true
  Mark(self)
end

function Table:Begin(texts)
  -- With no row sought, the cursor looks for the row it was on: a new sort keeps the player on his row.
  local under = self:Row()
  if not self.sought and under ~= nil then
    self.seek = under
  end
  self.sought, self.moved = false, false
  self.ask = self.ask + 1
  for i = 1, self.count do
    self.list[i] = nil
  end
  if self.keys then
    for i = 1, self.count do
      self.keys[i] = nil
    end
  end
  self.count, self.top, self.cursor, self.final, self.texts = 0, 1, 0, false, texts or {}
  Mark(self)
  return setmetatable({ of = self, ask = self.ask }, Rows)
end

function Table:Stop()
  self.ask = self.ask + 1
  if self.pending then
    self.pending()
    self.pending = nil
  end
end

function Table:Count()
  return self.count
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

-- Keeps the window on the cursor and inside the rows.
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
    self.top = self.cursor
  end
  if self.cursor > self.top + self.visible - 1 then
    self.top = self.cursor - self.visible + 1
  end
  if self.top < 1 then
    self.top = 1
  end
  -- The heading just above the window's first row stays in sight while the cursor is on that first row.
  if self.top > 1 and self.cursor == self.top and HeadingOf(self, self.list[self.top - 1]) then
    self.top = self.top - 1
  end
end

local function Index(self, row)
  local list = self.list
  for i = 1, self.count do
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
      self.cursor = at
    end
  end
end

-- A row comes in at `at`. At or above the cursor, the cursor's place and the window's move down with it, so
-- the cursor's row stays in the same line of the screen.
local function Put(self, row, at, key)
  table.insert(self.list, at, row)
  if self.keys then
    table.insert(self.keys, at, key)
  end
  self.count = self.count + 1
end

local function Insert(self, row, at, key)
  Put(self, row, at, key)
  if self.cursor >= at then
    self.cursor = self.cursor + 1
    self.top = self.top + 1
  end
end

-- The row at `at` goes. Above the cursor, the cursor's place and the window's move up with it.
local function Take(self, at)
  table.remove(self.list, at)
  if self.keys then
    table.remove(self.keys, at)
  end
  self.count = self.count - 1
  if at < self.cursor then
    self.cursor = self.cursor - 1
    if self.top > 1 then
      self.top = self.top - 1
    end
  end
end

function Table:Step(n)
  self.moved = true
  if self.onHeaders then
    if n > 0 and self.count > 0 then
      self.onHeaders = false
      Mark(self)
      return true
    end
    return false
  end
  if n < 0 and self.cursor <= math.max(1, Rest(self, 1, 1)) and self.columnCount > 0 then
    self.onHeaders = true
    Mark(self)
    return true
  end
  local to = Rest(self, math.max(1, math.min(self.count, self.cursor + n)), n > 0 and 1 or -1)
  if to == 0 or to == self.cursor or self.count == 0 then
    return false
  end
  self.cursor = to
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

-- ---------------------------------------------------------------- the reading's handle

function Rows:Live()
  return self.of.ask == self.ask
end

function Rows:Add(row)
  local tbl = self.of
  if tbl.ask == self.ask and row ~= nil then
    if tbl.byText then
      local key = KeyOf(tbl, row)
      Insert(tbl, row, Order.At(tbl.keys, tbl.count, key, tbl.sortOrder == "down"), key)
    else
      tbl.count = tbl.count + 1
      tbl.list[tbl.count] = row
    end
    if tbl.seek == row then
      Land(tbl)
    end
    Mark(tbl)
  end
end

function Rows:Place(row, position)
  local tbl = self.of
  if tbl.ask ~= self.ask or row == nil then
    return
  end
  local was = Index(tbl, row)
  local onIt = was ~= nil and was == tbl.cursor
  if was then
    Take(tbl, was)
  end
  local key = tbl.byText and KeyOf(tbl, row)
  local at = key and Order.At(tbl.keys, tbl.count, key, tbl.sortOrder == "down") or math.max(1, math.min(tbl.count + 1, position))
  if onIt then
    Put(tbl, row, at, key)
    tbl.cursor = at
  else
    Insert(tbl, row, at, key)
  end
  if tbl.seek == row then
    Land(tbl)
  end
  Clamp(tbl)
  Mark(tbl)
end

function Rows:Remove(row)
  local tbl = self.of
  local at = tbl.ask == self.ask and Index(tbl, row)
  if at then
    Take(tbl, at)
    Clamp(tbl)
    Mark(tbl)
  end
end

function Rows:Changed(row)
  local tbl = self.of
  if tbl.ask ~= self.ask then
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
  if tbl.ask == self.ask and not tbl.moved then
    tbl.seek = row
    Land(tbl)
    Clamp(tbl)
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
  if tbl.ask == self.ask and not tbl.final then
    tbl.final = true
    Mark(tbl)
  end
end

-- ---------------------------------------------------------------- drawing


-- Words a row's cells, or its heading across the row, and sets its frame and icon.
local function Word(self, slot, row)
  local heading = HeadingOf(self, row)
  Show(slot, "heading", heading, Words)
  local path = nil
  for c = 1, self.columnCount do
    local column = self.columns[c]
    if heading then
      slot.cells[c]:SetText("")
    elseif c == self.iconAt then
      local ran, made = Guard.Call("an icon of the table", column.cell, row, self.place)
      path = ran and made or nil
    else
      local ran, text = Guard.Call("a cell of the table", column.cell, row, self.place)
      slot.cells[c]:SetText(ran and text ~= nil and tostring(text) or "")
    end
  end
  Show(slot, "icon", type(path) == "string" and path ~= "" and path or nil, Texture)
  local color = nil
  if self.frameOf and not heading then
    local ran, made = Guard.Call("a row's frame", FrameOf, self.frameOf, row, self.place)
    color = ran and made or nil
  end
  Show(slot, "frame", color, EdgeColor)
  slot.row, slot.stale = row, false
end

local function DrawHeaders(self)
  for c = 1, self.columnCount do
    local column = self.columns[c]
    local text = column.header or ""
    if column.id == self.sortColumn then
      text = text .. (self.sortOrder == "up" and UP or DOWN)
    end
    self.headerLabels[c]:SetText(text)
  end
  self.headersStale = false
end

local function DrawCursor(self)
  local slot = self.slots[self.cursor - self.top + 1]
  local onRow = not self.onHeaders and self.cursor > 0 and slot ~= nil and not self.unfocused
  self.rowCursor:SetHidden(not onRow)
  if onRow then
    self.rowCursor:ClearAnchors()
    self.rowCursor:SetAnchorFill(slot.control)
  end
  local onHeader = self.onHeaders and not self.unfocused
  self.headerCursor:SetHidden(not onHeader)
  if onHeader then
    self.headerCursor:ClearAnchors()
    self.headerCursor:SetAnchorFill(self.headerLabels[self.headerAt])
  end
end

local function DrawEmpty(self)
  local text = nil
  if self.count == 0 then
    text = self.final and self.texts.empty or self.texts.reading
    if type(text) == "function" then
      local ran, made = Guard.Call("the table's empty text", text)
      text = ran and made or ""
    end
  end
  self.empty:SetHidden(text == nil)
  if text ~= nil then
    self.empty:SetText(text)
  end
end

local function Tell(self)
  local row, header = self:Row(), self:Header()
  if row ~= self.toldRow or header ~= self.toldHeader or self.toldAsk ~= self.ask then
    self.toldRow, self.toldHeader, self.toldAsk = row, header, self.ask
    if self.heard then
      Guard.Call("the table's cursor", self.heard, row, header)
    end
  end
end

-- The row controls are recycled: a control that already shows a row wanted in another line of the window is
-- moved to that line, so a scroll by one row words one row and re-anchors the rest.
local function Recycle(self)
  local slots = self.slots
  for i = 1, self.visible do
    local index = self.top + i - 1
    local row = self.list[index]
    if index <= self.count and slots[i].row ~= row then
      for j = 1, self.visible do
        if slots[j].row == row and slots[j].shown then
          slots[i], slots[j] = slots[j], slots[i]
          break
        end
      end
    end
  end
end

local function DrawRow(self, slot, line, row)
  if slot.line ~= line then
    slot.control:ClearAnchors()
    slot.control:SetAnchor(TOPLEFT, self.rowsControl, TOPLEFT, 0, (line - 1) * self.rowHeight)
    slot.line = line
  end
  if slot.row ~= row or slot.stale or not slot.shown then
    Word(self, slot, row)
  end
  if not slot.shown then
    slot.control:SetHidden(false)
    slot.shown = true
  end
  if slot.final ~= self.final then
    slot.control:SetAlpha(self.final and 1 or DIM)
    slot.final = self.final
  end
end

function Table:Draw()
  self.pending = nil
  if self.cursor < 1 and self.count > 0 then
    self.cursor = 1
    Land(self)
  end
  Clamp(self)
  if self.headersStale then
    DrawHeaders(self)
  end
  Recycle(self)
  for i = 1, self.visible do
    local slot = self.slots[i]
    local index = self.top + i - 1
    if index <= self.count then
      DrawRow(self, slot, i, self.list[index])
    elseif slot.shown then
      slot.control:SetHidden(true)
      slot.shown, slot.row = false, nil
    end
  end
  DrawCursor(self)
  DrawEmpty(self)
  Tell(self)
end

GM.Table = Table
