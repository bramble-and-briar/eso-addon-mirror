-- TableWidths: the one rule by which every table shares its row among its columns, and where their words stand
-- (ui/TableDraw.lua paints by it; ui/Table.lua holds the state).
--
--   TableWidths.Lay(tbl)             a view's columns: the headers' words, each header's need, and the widths from
--                                    the headers alone (no row has been worded yet)
--   TableWidths.Fresh(tbl)           a new list (an opening, a sort, a filter, the words): every column back to its
--                                    header's need, to grow again by the rows worded in the window
--   TableWidths.Measure(tbl, text)   the width of a cell's words, as the cells' font lays them out
--   TableWidths.Fold(tbl, slot, c)   a cell of the window worded: its column wants at least its words' width
--   TableWidths.Place(tbl)           the widths by the rule from what each column wants, and the columns placed
--   TableWidths.Fit(tbl, slot, c)    a cell's words placed in it: by its kind, or from the left where they are cut
--   TableWidths.Align(column)        "left", "center" or "right": where a column's words stand, by its kind
--   TableWidths.Past(column)         the room the sort's arrow takes past a column's right edge
--   TableWidths.Said(tbl)            the export's words on the widths: each column's width and its words', and the
--                                    cells in sight that are cut
--
-- The rule (James, 20:05 on 2026-12-09: "The first column cuts off item names with ellipses, but there's still a
-- ton of space before it gets to the state column ... the guild column at the very end is very cramped and cut off.
-- I think the space could be distributed better, probably across all the tables"). Each column is as wide as the
-- widest words among its header (and the arrow's room where it sorts) and its cells worded in the window since the
-- list began; an icon column as its view declares. The name column (kind "name", else the first) takes all the rest
-- of the row, as the old add-on's name took what its figures left (GuildSalesLedgerTableUtils.lua:117-137). Only
-- where the rest is short of the name's floor (FILL_MIN, or less where its words need less) do the word columns give
-- room, in proportion to what they have above their header's need, and show an ellipsis; figures and marks never
-- give room (a cut figure is a wrong figure). So no word is cut while room stands empty beside it, and no last column
-- is cramped while the name has more than its floor. A column widens as a wider value comes into the window (the
-- name narrows by as much) and narrows only at the next new list: an opening, a sort, a filter or the words.
--
-- Where words stand (James, 20:36: "The column contents should be centered. If they're overflowing, they should be
-- anchored on the left side so you can read the text in order before the ellipses cuts it off."): by the column's
-- kind (ALIGN), and from the left in a cell whose words are wider than it. A header's words stand over its column as
-- its cells' do; the sort's arrow 2 after them (the game's sort headers, zo_sortheadergroup.lua:6, 53-63).
--
-- Measuring: one label of the cells' font (Screen.xml's HeadersMeasure, no width, drawn at alpha 0) is given a
-- cell's words as its label is (TableDraw's Text, the one door for a cell's words, and only where they changed) and
-- read back: two engine calls a changed cell, no Lua garbage (the words already exist). Held: per table the wants
-- beside the widths, per row control each cell's words' width and alignment, all numbers in arrays made once.
local GM = GuildMarket
local FocusBox = GM.FocusBox

local TableWidths = {}

-- The room at each end of a row and between two columns: the game's gamepad lists' (zo_interactivesortfilterlist_
-- gamepad.lua: ZO_GAMEPAD_INTERACTIVE_FILTER_HIGHLIGHT_PADDING 10, the focus box's, ..._LIST_HEADER_DOUBLE_PADDING_X 14).
local PAD, GAP = FocusBox.PAD, 14
-- The sort's arrow (Screen.xml's HeadersArrow, the game's ZO_SortHeaderArrow 16 wide) and the room between the words
-- and it: the game's SORT_ARROW_OFFSET_X (zo_sortheadergroup.lua:6), after the words whatever their alignment.
TableWidths.ARROW, TableWidths.BESIDE = 16, 2
local ARROW, BESIDE = TableWidths.ARROW, TableWidths.BESIDE
-- The name's floor: the game's trader results give their Item 290 at font 34 (ingame/tradinghouse/gamepad/
-- tradinghouse_browseresults_gamepad.lua:2), 230 at the cells' 27.
local FILL_MIN = 230

-- Where a column's words stand in it, by the column's kind (ui/Views.lua), one rule for every view: the name at the
-- left, as every list of the game has it (the trader's results, the add-on browser); every other kind centred. A
-- column with no kind is a figure. (Prices at the right, as the game's trader results, is one entry here.)
local ALIGN = { name = "left", icon = "left", words = "center", figure = "center", symbol = "center" }
local TEXT_ALIGN = { left = TEXT_ALIGN_LEFT, center = TEXT_ALIGN_CENTER, right = TEXT_ALIGN_RIGHT }

function TableWidths.Align(column)
  return ALIGN[column.kind or "figure"]
end
local Align = TableWidths.Align

-- The sort's arrow stands after the header's words, and the column keeps its room: where the words start at the
-- column's left, inside it; where they are centred, as the game's centred sort header has them (the words centred,
-- the arrow at half their width + 2: zo_sortheadergroup.lua:60-62), the column is the words and the arrow's room, so
-- in the narrowest column the arrow stands at most half its room (9) past the column's edge, inside the GAP (14) or the
-- row's PAD (10) and the box round the header (PAD out); where they end on the column's right edge, past it (the old
-- add-on's way: its headers 15 wider than their columns, GuildSalesLedgerTableUtils.lua:123-136).
local function ArrowIn(column)
  local align = column.sorts and Align(column)
  return (align == "left" or align == "center") and ARROW + BESIDE or 0
end

function TableWidths.Past(column)
  return column.sorts and Align(column) == "right" and BESIDE + ARROW or 0
end

-- The room after a column: GAP to the next, PAD at the row's end; the arrow's at least where it stands past the edge.
local function After(self, c)
  local room = c == self.columnCount and PAD or GAP
  return math.max(room, TableWidths.Past(self.columns[c]))
end

-- What a column wants from its header alone: its words as the label lays them out (in its case, markup and all),
-- and the arrow's room inside the column; an icon column its declared width.
local function Need(self, c)
  local column = self.columns[c]
  if column.kind == "icon" then
    return column.width
  end
  local words = (column.header or "") ~= "" and self.headerLabels[c]:GetTextWidth() or 0
  return math.ceil(words + ArrowIn(column))
end

function TableWidths.Measure(self, text)
  if text == "" then
    return 0
  end
  self.measure:SetText(text)
  return self.measure:GetTextWidth()
end

function TableWidths.Fold(self, slot, c)
  local wide = math.ceil(slot.wide[c] or 0)
  if wide > self.wants[c] then
    self.wants[c] = wide
    if wide > self.widths[c] then
      self.relay = true
    end
  end
end

function TableWidths.Fit(self, slot, c)
  local column = self.columns[c]
  local align = (slot.wide[c] or 0) > self.widths[c] and TEXT_ALIGN_LEFT or TEXT_ALIGN[Align(column)]
  if slot.aligned[c] ~= align then
    slot.aligned[c] = align
    slot.cells[c]:SetHorizontalAlignment(align)
  end
end

-- Takes `short` from the word columns other than the name, in proportion to the room each has above its need; the
-- room taken.
local function Give(self, short)
  local n, widths, needs = self.columnCount, self.widths, self.needs
  local spare = 0
  for c = 1, n do
    if c ~= self.fill and self.columns[c].kind == "words" then
      spare = spare + widths[c] - needs[c]
    end
  end
  local take = math.min(short, spare)
  local left = take
  for c = 1, n do
    if c ~= self.fill and self.columns[c].kind == "words" and spare > 0 then
      local part = math.min(left, math.floor(take * (widths[c] - needs[c]) / spare))
      widths[c], left = widths[c] - part, left - part
    end
  end
  for c = 1, n do            -- what the rounding left over: a unit a column, from the first
    if left > 0 and c ~= self.fill and self.columns[c].kind == "words" and widths[c] > needs[c] then
      widths[c], left = widths[c] - 1, left - 1
    end
  end
  return take - left
end

-- The columns placed across the row, their cells and headers, at the widths of the rule.
local function Anchor(self)
  local x, widths = PAD, self.widths
  for c = 1, self.columnCount do
    local column, header = self.columns[c], self.headerLabels[c]
    for i = 1, self.visible do
      local slot = self.slots[i]
      local cell = slot.cells[c]
      cell:ClearAnchors()
      cell:SetAnchor(LEFT, slot.control, LEFT, x, 0)
      cell:SetWidth(widths[c])
      TableWidths.Fit(self, slot, c)
    end
    self.lefts[c] = x
    header:ClearAnchors()
    local align = Align(column)
    if align == "right" then
      header:SetAnchor(RIGHT, self.headers, LEFT, x + widths[c], 0)
    elseif align == "center" then
      header:SetAnchor(CENTER, self.headers, LEFT, x + widths[c] / 2, 0)
    else
      header:SetAnchor(LEFT, self.headers, LEFT, x, 0)
    end
    x = x + widths[c] + After(self, c)
  end
  self.headersMoved = true
end

function TableWidths.Place(self)
  local n, widths, wants, needs, fill = self.columnCount, self.widths, self.wants, self.needs, self.fill
  local rest = self.rowsControl:GetWidth() - PAD
  for c = 1, n do
    widths[c] = c ~= fill and math.max(wants[c], needs[c]) or 0
    rest = rest - widths[c] - After(self, c)
  end
  local floor = math.max(needs[fill], math.min(FILL_MIN, wants[fill]))
  if rest < floor then
    rest = rest + Give(self, floor - rest)
  end
  widths[fill] = math.max(rest, needs[fill])
  self.lack = math.max(0, needs[fill] - rest)
  self.relay = false
  self.moves = self.moves + (self.seen and 1 or 0)
  Anchor(self)
end

function TableWidths.Lay(self)
  self.fill = 1
  for c = self.columnCount, 1, -1 do
    if self.columns[c].kind == "name" then
      self.fill = c
    end
  end
  for c = 1, self.columnCount do
    self.headerLabels[c]:SetText(self.columns[c].header or "")
    self.needs[c] = Need(self, c)
    self.wants[c], self.widths[c] = self.needs[c], self.needs[c]   -- until the drawing that lays them places them
  end
  self.relay, self.seen, self.moves = true, false, 0   -- placings counted from the view's first painting (TableDraw.Laid)
end

function TableWidths.Fresh(self)
  for c = 1, self.columnCount do
    self.wants[c] = self.needs[c]
  end
  for i = 1, self.visible do
    self.slots[i].stale = true    -- worded again, so the window's words are folded in afresh
  end
  self.fresh, self.relay = false, true
end

-- "; widths name 320 (words 300), state 76 (76), ...; no cell in sight cut" or "...; cut in sight: name 2, guild 1":
-- each column's width and the widest words it was asked to hold (header and arrow included), and the cells in sight
-- whose words are wider than their column.
function TableWidths.Said(self)
  local widths, cut = "", ""
  for c = 1, self.columnCount do
    local id, cuts = tostring(self.columns[c].id), 0
    for i = 1, self.visible do
      local slot = self.slots[i]
      cuts = cuts + ((slot.shown and (slot.wide[c] or 0) > self.widths[c]) and 1 or 0)
    end
    widths = string.format("%s%s %s %.0f (%.0f)", widths, c > 1 and "," or "", id, self.widths[c], self.wants[c])
    cut = cuts > 0 and string.format("%s%s %s %.0f", cut, cut ~= "" and "," or "", id, cuts) or cut
  end
  return "; widths" .. widths .. (cut == "" and "; no cell in sight cut" or "; cut in sight:" .. cut)
end

GM.TableWidths = TableWidths
