-- TableDraw: how a table's state is painted on its row controls (ui/Table.lua holds the state and says when). It
-- moves no cursor and no window: it draws the rows from the window's first row on, the headers, the cursor and the
-- empty text, as they stand.
--
--   TableDraw.Lay(tbl)                lays tbl's columns out across its row, for the view's columns: the headers'
--                                     words, the cells in use, the icon's place; the widths follow in the same
--                                     drawing (Columns, below). Once a view, in the drawing its first list lands
--                                     in (ui/Table.lua's Landing); each cell's words are set anew at its next wording
--   TableDraw.Blank(tbl)              nothing on show: no row, no header (a showing begins: nothing of one before
--                                     is left in sight until its first list lands)
--   TableDraw.Paint(tbl)              paints tbl as it stands
--   TableDraw.Laid(tbl)               the export's line on how the columns were laid out, after the first painting
--                                     with a row in sight of a list whole (rows:Final): where the first column
--                                     starts and the last ends in the rows, and where the rows stand on the screen;
--                                     each column's width and its words' (TableWidths.Said); each column blank on every
--                                     row in sight, with why (its cell failed, gave nothing, was worded "", or its
--                                     label lost its words), so an export says whether a whole column showed blank
--   TableDraw.Told(tbl)               the export's lines after a drawing: where a sort left the cursor and the window
--                                     once its rows are in; where a place asked again moved them as its rows took the
--                                     place of those on show, only where it did
--
-- Columns: ui/TableWidths.lua's rule shares the row among them by the words they hold and places each cell's and
-- header's words by the column's kind; Text measures a cell's words as it sets them, and the drawing places the
-- columns again where a column's words grew past it or a new list began. The sort's arrow stands just after the
-- sorted header's words, as the game's own sort headers have it. The header the cursor is on is boxed
-- (ui/FocusBox.lua, the headers' Box): round its whole column, PAD out at each side (the room the rows' cursor leaves
-- a row's first words), as the game's own lists box a focused header.
--
-- The row controls are recycled as the window moves, so a scroll words only the row that came into sight. A row is
-- worded when it comes into sight or its slot is marked stale, by calling each column's cell(row, place). Until the
-- reading is final a row in sight is drawn dimmed (a reading past ui/Table.lua's wait). A row's frame, its
-- icon, whether it is a heading and whether a group's line runs along its top (TableSections.Line: asked of every
-- row in sight at each painting, since the row above it may have changed) are set on its control only where they
-- differ from what the control shows. A row a view's span(row, place) gives words for is drawn as those words across
-- the row after its icon (the icon the span gives, in the icon column's place), no cell asked and no frame: a row of
-- another kind among the table's (the Market's saved searches), which the cursor stops on as on any row. They are
-- set only where they
-- differ from what the control shows; they are children of the row's control, so they move with it. Where the
-- window stands in the list is shown by the fade at an edge with rows beyond (Fade) and the scroll bar (Bar).
local GM = GuildMarket
local Guard = GM.Guard
local Log = GM.Log
local Controls = GM.Controls
local FocusBox = GM.FocusBox
local Sections = GM.TableSections
local Widths = GM.TableWidths

local TableDraw = {}

local DIM = 0.55            -- a row's alpha while the order is not final
-- The sort's one arrow, the game's own of a sort header (common/globals/commontextures.lua: ZO_ICON_SORT_ARROW_UP and
-- _DOWN, set by libraries/zo_sortheadergroup/zo_sortheadergroup.lua's UpdateArrowTexture), 16 by 16 as its
-- ZO_SortHeaderArrow, centred on the words' height. The list_sortHeader_icon_ textures drew both arrows at once.
local DOWN = "EsoUI/Art/Miscellaneous/list_sortDown.dds"
local UP = "EsoUI/Art/Miscellaneous/list_sortUp.dds"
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

-- A cell's words, set only where they differ from what it shows: true where they did. slot.words[c] is what the
-- label of column c shows (false: the cell is hidden, out of the view's use; nil: not known, after Lay), so every
-- word a cell's label is given, and its hiding, goes through here, an icon's empty cell and a heading's included; a
-- label set anywhere else would part from it, and a later row with those words would be left showing what the label
-- held (a whole column blank until a scroll handed its slots other rows).
local function Text(self, slot, c, text)
  local was = slot.words[c]
  if was == text then
    return false
  end
  slot.words[c] = text
  if text then
    slot.cells[c]:SetText(text)
  end
  if (text == false) ~= (was == false) then
    slot.cells[c]:SetHidden(text == false)
  end
  slot.wide[c] = text and Widths.Measure(self, text) or 0   -- its words' width, for the width rule (ui/TableWidths.lua)
  return true
end

-- Why a cell was worded "" where its column gave no words (slot.why[c], for the line on blank columns: Blanks).
local FAILED, NOTHING = 1, 2

-- Words a row's cells, or its heading across the row, and sets its frame and icon. True where a cell's words
-- changed.
local function Word(self, slot, row, heading)
  local span, spanIcon = nil, nil
  if self.spanOf and not heading then
    local ran, text, icon = Guard.Call("a span of the table", self.spanOf, row, self.place)
    span, spanIcon = ran and text or nil, ran and icon or nil
  end
  Show(slot, "heading", heading, Words)
  Show(slot, "span", span, Words)
  local path, changed = spanIcon, false
  for c = 1, self.columnCount do
    local column = self.columns[c]
    if heading or span then
      changed = Text(self, slot, c, "") or changed
    elseif c == self.iconAt then
      changed = Text(self, slot, c, "") or changed   -- an icon's cell holds no words, whatever a view before set there
      local ran, made = Guard.Call("an icon of the table", column.cell, row, self.place)
      path = ran and made or nil
    else
      local ran, text = Guard.Call("a cell of the table", column.cell, row, self.place)
      changed = Text(self, slot, c, ran and text ~= nil and tostring(text) or "") or changed
      slot.why[c] = not ran and FAILED or text == nil and NOTHING or nil
    end
    if c ~= self.iconAt then
      Widths.Fold(self, slot, c)   -- the column wants its words' width; they stand by its kind, or from the left if cut
      Widths.Fit(self, slot, c)
    end
  end
  Show(slot, "icon", type(path) == "string" and path ~= "" and path or nil, Texture)
  local color = nil
  if self.frameOf and not heading and not span then
    local ran, made = Guard.Call("a row's frame", FrameOf, self.frameOf, row, self.place)
    color = ran and made or nil
  end
  Show(slot, "frame", color, EdgeColor)
  slot.row, slot.stale = row, false
  return changed
end

-- ---------------------------------------------------------------- the columns (Columns, above)

function TableDraw.Lay(self)
  for c = 1, #self.headerLabels do
    local column = self.columns[c]
    for i = 1, self.visible do
      local slot = self.slots[i]
      if not column then
        Text(self, slot, c, false)      -- a cell the view does not use is hidden
      else
        if slot.words[c] == false then
          Text(self, slot, c, "")       -- in use again: shown
        end
        slot.words[c] = nil             -- a view's columns: its cells' words are set anew, whatever they showed
      end
    end
    self.headerLabels[c]:SetHidden(column == nil)
  end
  for i = 1, self.visible do
    local slot = self.slots[i]
    slot.stale = true
    if self.iconAt then
      slot.parts.icon:ClearAnchors()
      slot.parts.icon:SetAnchor(LEFT, slot.cells[self.iconAt], LEFT, 0, 0)
    end
  end
  Widths.Lay(self)
  self.lay, self.laid, self.markTold, self.fadeTold = false, true, false, false
end

function TableDraw.Blank(self)
  for i = 1, self.visible do
    local slot = self.slots[i]
    if slot.shown then
      slot.control:SetHidden(true)
      slot.shown, slot.row = false, nil
    end
  end
  for c = 1, #self.headerLabels do
    self.headerLabels[c]:SetHidden(true)
  end
  self.arrow:SetHidden(true)
  self.empty:SetHidden(true)
  self.scrollBar:SetHidden(true)
  self.barCount, self.barTop = nil, nil
end

-- The columns blank on every row in sight (a heading row left out), each with why: its cell failed, gave nothing,
-- or the label lost the words the table holds it shows (slot.words); the rest were worded "" by their cell. Read off
-- the labels, so the line tells what he saw. "" where no row is in sight.
local function Blanks(self)
  local rows, said = 0, nil
  for i = 1, self.visible do
    local slot = self.slots[i]
    rows = rows + ((slot.shown and slot.shows.heading == nil) and 1 or 0)
  end
  for c = 1, rows > 0 and self.columnCount or 0 do
    local blank, failed, nothing, lost = 0, 0, 0, 0
    for i = 1, self.visible do
      local slot = self.slots[i]
      if slot.shown and slot.shows.heading == nil and slot.cells[c]:GetText() == "" then
        blank = blank + 1
        failed = failed + (slot.why[c] == FAILED and 1 or 0)
        nothing = nothing + (slot.why[c] == NOTHING and 1 or 0)
        lost = lost + ((slot.words[c] or "") ~= "" and 1 or 0)
      end
    end
    if blank == rows and c ~= self.iconAt then
      local empty = blank - failed - nothing - lost
      local why = (failed > 0 and ", " .. failed .. " failed" or "") .. (nothing > 0 and ", " .. nothing
        .. " gave nothing" or "") .. (lost > 0 and ", " .. lost .. " lost their words" or "")
        .. (empty > 0 and ", " .. empty .. " worded empty" or "")
      said = string.format("%s%s %s (%s)", said or "", said and "," or "", tostring(self.columns[c].id), why:sub(3))
    end
  end
  return rows == 0 and "" or said and string.format("; blank on all %.0f row(s) in sight:%s", rows, said)
    or string.format("; no column blank on all %.0f row(s) in sight", rows)
end

-- "placed again N": every placing of the columns after the view's first painting, its headers then on show with
-- or without rows (a reading past the wait shows them over its reading text), so N is 0 only where nothing he saw
-- moved before the line.
-- Measured on a row in sight only: the engine places a hidden control only once it is shown, so a row not yet
-- drawn reads where it stood before (the 0.1.11 exports' "span 1242 to 2452" and "-86 to 1124" on a page's first
-- drawing, its rows not yet come). Until a row is in sight the line waits (self.laid stays).
function TableDraw.Laid(self)
  if not self.final then
    return                     -- the widths the line tells are those of the list whole
  end
  local shown = nil
  for i = 1, self.visible do
    if self.slots[i].shown and shown == nil then
      shown = self.slots[i]
    end
  end
  if not shown then
    return
  end
  self.laid = false
  local rows, cells = self.rowsControl, shown.cells
  local origin, cut = rows:GetLeft(), ""
  for c = 1, self.columnCount do
    local header = self.headerLabels[c]
    if header:WasTruncated() or self.needs[c] > self.widths[c] then
      cut = cut .. string.format("%s %s %.0f wide for words %.0f", cut == "" and "" or ",", self.columns[c].header,
        self.widths[c], self.needs[c])
    end
  end
  Log.Add("ui U12", "the table at %s: its %.0f columns span %.0f to %.0f of its rows' %.0f, the rows %.0f in from the "
    .. "screen's left%s; placed again %.0f time(s) after it was first shown; %s%s%s",
    tostring(self.place and self.place.name), self.columnCount, cells[1]:GetLeft() - origin,
    cells[self.columnCount]:GetRight() - origin, rows:GetWidth(), origin, Widths.Said(self), self.moves,
    cut == "" and "every header's words fit" or "headers whose words do not fit:" .. cut,
    self.lack > 0 and string.format("; the row lacks %.0f for its headers' words", self.lack) or "", Blanks(self))
end

-- ---------------------------------------------------------------- the painting

-- The headers' colours, as the game's sort headers have them (zo_sortheadergroup.lua:25, 108-136): the sorted one
-- in the selected text colour, the rest in the normal; their words are Lay's. And the sort's arrow.
local function DrawHeaders(self)
  local sorted = nil
  for c = 1, self.columnCount do
    local column = self.columns[c]
    Controls.Color(self.headerLabels[c], column.id == self.sortColumn and "selected" or "normal")
    if column.id == self.sortColumn then
      sorted = c
    end
  end
  local arrow = self.arrow
  arrow:SetHidden(sorted == nil)
  if sorted then
    local label = self.headerLabels[sorted]
    arrow:SetTexture(self.sortOrder == "up" and UP or DOWN)
    arrow:ClearAnchors()
    arrow:SetAnchor(LEFT, label, RIGHT, Widths.BESIDE, 0)
  end
  self.headersStale, self.headersMoved = false, true
end

-- The box round the header at c: the whole column's header, PAD out at each side, the arrow's room after it
-- taken in where the arrow stands past its right edge, as the game's own lists box a focused header
-- (ZO_GamepadInteractiveSortFilterHeaderHighlight: 10 out each side of the header, its full height). The first box
-- of a view writes its line: the box against the words, and the room the rows' cursor leaves the first column's
-- words; the header by its column's id, since an icon header's words are markup.
local function BoxHeader(self, c)
  local column = self.columns[c]
  local past = Widths.Past(column)
  FocusBox.Span(self.headerBox, self.headers, self.lefts[c], self.lefts[c] + self.widths[c] + past)
  if not self.markTold then
    self.markTold = true
    FocusBox.Said(self.headerBox, self.headerLabels[c], "the header " .. tostring(column.id)
      .. (column.id == self.sortColumn and ", with the sort's arrow after its words," or "") .. " at "
      .. tostring(self.place and self.place.name), self.slots[1].cells[1]:GetLeft() - self.rowsControl:GetLeft())
  end
end

local function DrawCursor(self)
  local slot = self.slots[self.cursor - self.top + 1]
  local onRow = not self.onHeaders and self.cursor > 0 and slot ~= nil and not self.unfocused
  self.rowCursor:SetHidden(not onRow)
  if onRow then
    self.rowCursor:ClearAnchors()
    self.rowCursor:SetAnchorFill(slot.control)
  end
  local at = self.onHeaders and not self.unfocused and self.headerAt or nil
  if at ~= self.marked or (at and self.headersMoved) then
    self.marked, self.headersMoved = at, false
    self.headerBox:SetHidden(at == nil)
    if at then
      BoxHeader(self, at)
    end
  end
end

local function DrawEmpty(self)
  if self.count == 0 and self.final and not self.ended then
    return                      -- (asked again over a list with no row: its words stand until the new reading ends, or outlasts the wait)
  end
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

local function Shown() end  -- a part shown or hidden, and nothing more to set on it

local function DrawRow(self, slot, line, row, index)
  if slot.line ~= line then
    slot.control:ClearAnchors()
    slot.control:SetAnchor(TOPLEFT, self.rowsControl, TOPLEFT, 0, (line - 1) * self.rowHeight)
    slot.line = line
  end
  if slot.row ~= row or slot.stale or not slot.shown then
    local same = slot.row == row and slot.shown
    if Word(self, slot, row, Sections.Heading(self, row)) and same and index == self.cursor then
      self.cursorChanged = true        -- the cursor's own row worded anew with other words: its figures moved
    end
  end
  Show(slot, "line", Sections.Line(self, index) or nil, Shown)
  if not slot.shown then
    slot.control:SetHidden(false)
    slot.shown = true
  end
  local bright = self.final
  if slot.final ~= bright then
    slot.control:SetAlpha(bright and 1 or DIM)
    slot.final = bright
  end
end

-- The fade at the table's top where rows lie above the window, and at its bottom where rows lie below it; none
-- at an end in sight (James: "When you are at the very top of the table, or when you see the top of the table, there
-- should not be a fade anymore"). As the game's own scroll lists do (libraries/zo_templates/scrolltemplates.lua:10,
-- 253-297: each end fades over the distance left to scroll that way, up to MAX_FADE_DISTANCE_UI 64), on the rows'
-- Scroll: a row beyond fades 52, two or more 64. The cursor never stands on a faded row: the window moves while the
-- cursor is still MARGIN rows from an edge with rows beyond (ui/Table.lua's Step), as the game's lists keep their
-- selection off the fade. James reversed the fixed 32 (20:05, 2026-12-09: "I guess the fade-out when scrolling at the
-- bottom and the top is also different"). Set only where it changed, so a still table costs nothing; the first fade
-- of a view writes one line.
local FADE = 64

local function Fade(self)
  local above, below = self.top - 1, math.max(self.count - (self.top + self.visible - 1), 0)
  local top, bottom = math.min(above * self.rowHeight, FADE), math.min(below * self.rowHeight, FADE)
  if top ~= self.fadeTop then
    self.fadeTop = top
    self.rowsControl:SetFadeGradient(1, 0, top > 0 and 1 or 0, top)
  end
  if bottom ~= self.fadeBottom then
    self.fadeBottom = bottom
    self.rowsControl:SetFadeGradient(2, 0, bottom > 0 and -1 or 0, bottom)
  end
  if (top > 0 or bottom > 0) and not self.fadeTold then
    self.fadeTold = true
    Log.Add("ui U12", "the table at %s fades at its %s: %.0f row(s) above the window, %.0f below; %.0f and %.0f long; "
      .. "the scroll bar's thumb %.0f of %.0f high, %.0f down", tostring(self.place and self.place.name),
      top > 0 and bottom > 0 and "top and bottom" or top > 0 and "top" or "bottom", above, below, top, bottom,
      self.barThumb, self.scrollBar:GetHeight(), self.barDown)
  end
end

-- The scroll bar at the rows' right, as the game's own gamepad lists draw theirs and his older add-on's list had it
-- (ZO_ScrollList_Gamepad's ScrollBar; ResizeScrollBar, libraries/zo_templates/scrolltemplates.lua:1777-1806): the
-- thumb as high as the bar times the share of the list in sight, as far down the bar's free height as the window's
-- first row stands down the rows it can move through, the bar hidden where the list fits the window
-- (hideScrollBarOnDisabled, :334). The thumb is never less than THUMB, the game template's own thumbHeight
-- (scrolltemplates_gamepad.xml:5), so a trader's 4903 listings keep a thumb in sight (13 of them would be 2 high).
-- Drawn from the counts the table holds, and set only where the list's length or the window's first row changed.
local THUMB = 32

local function Bar(self)
  local count, top = self.count, self.top
  if count == self.barCount and top == self.barTop then
    return
  end
  self.barCount, self.barTop = count, top
  local beyond = count - self.visible
  self.scrollBar:SetHidden(beyond <= 0)
  if beyond <= 0 then
    self.barThumb, self.barDown = 0, 0
    return
  end
  local high = self.scrollBar:GetHeight()
  self.barThumb = math.max(high * self.visible / count, THUMB)
  self.barDown = (high - self.barThumb) * (top - 1) / beyond
  self.thumb:SetHeight(self.barThumb)
  self.thumb:ClearAnchors()
  self.thumb:SetAnchor(TOP, self.scrollBar, TOP, 0, self.barDown)
end

function TableDraw.Told(self)
  if self.sorted then
    self.sorted = false
    Log.Add("ui U13", "the table sorted by %s %s has its %.0f rows: the cursor on row %.0f%s, the window's first row %.0f%s",
      self.sortColumn, self.sortOrder, self.count, self.cursor, self.onHeaders and " (from the headers)" or "",
      self.top, self.moved and "; the player moved the cursor" or "")
  end
  local was = self.swapped
  if was then
    self.swapped = nil
    if was.cursor ~= self.cursor or was.top ~= self.top then
      Log.Add("ui U13", "the table read again at %s moved: the cursor from row %.0f to %.0f, the window's first row from "
        .. "%.0f to %.0f (%.0f rows, were %.0f)", tostring(self.place and self.place.name), was.cursor, self.cursor,
        was.top, self.top, self.count, was.count)
    end
  end
end

function TableDraw.Paint(self)
  if self.headersStale then
    DrawHeaders(self)
  end
  if self.fresh then
    Widths.Fresh(self)
  end
  Recycle(self)
  for i = 1, self.visible do
    local slot = self.slots[i]
    local index = self.top + i - 1
    if index <= self.count then
      DrawRow(self, slot, i, self.list[index], index)
    elseif slot.shown then
      slot.control:SetHidden(true)
      slot.shown, slot.row = false, nil
    end
  end
  if self.relay then
    Widths.Place(self)         -- a column's words grew past it, or a new list: the widths by the rule again
  end
  self.seen = true             -- the view's columns on show, headers at least: a placing from here moves them
  DrawCursor(self)
  DrawEmpty(self)
  Bar(self)
  Fade(self)
end

GM.TableDraw = TableDraw
