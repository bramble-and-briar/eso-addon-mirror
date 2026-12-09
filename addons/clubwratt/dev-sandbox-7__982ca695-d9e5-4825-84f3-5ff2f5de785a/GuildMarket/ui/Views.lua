-- Views: where a feature declares a view, the table a place shows. To add a view, write one file under
-- features/<name>/ that calls Views.Declare once, as below, and name the view in a place of ui/Nav.lua.
--
--   Views.Declare({
--     name    = "market",
--     columns = {                               -- left to right, ten at most
--       { id = "name",  header = "Item",  width = 380, align = "left",
--         cell = function(row, place) return ItemName(row) end },
--       { id = "price", header = "Price", width = 110, sorts = true, first = "down",
--         cell = function(row, place) return Text.Gold(PriceOf(row)) end },
--     },
--     frame   = function(row, place) return IsSuper(row) and "gold" or nil end,   -- a row's frame, or none
--     heading = function(row, place) return row == "all" and "All traders" or nil end,  -- a heading row's words
--     words   = function(row, place, add) add("Bought 2 for 1.2K") end,   -- the row's words under its tooltip
--     sort    = { column = "price", order = "down" },     -- the order a first opening asks for
--     filters = {
--       { id = "deals", kind = "tick",   label = "Deals", default = true },
--       { id = "seen",  kind = "choice", label = "Seen",  default = "week",
--         options = { { id = "day", label = "1d" }, { id = "week", label = "7d" } } },
--       { id = "words", kind = "words",  label = "Search" },
--     },
--     read    = function(ask, rows) ... return cancel end,
--     empty   = "Nothing listed",               -- or function(ask) return text end, asked once the reading
--                                               -- has ended with no row: it can say why
--     reading = "Reading...",
--     beside  = function(row, place) return link end,        -- or: return nil, title, text
--     get     = function(row, name) return value end,        -- what Nav's "row.<name>" reads from a row
--   })
--
-- A ROW is whatever value the feature chooses to stand for one line: an item's number, a listing's place, a
-- small text. The table keeps rows in one flat list and never looks inside one; it words a row only while the
-- row is in sight, by calling each column's cell(row, place), which returns the text to show. So a feature
-- makes no table for a row, and the screen works no figure out.
--
-- The READING. read(ask, rows) is called each time the place opens or the player changes the sort, a filter or
-- the words. ask holds what was asked: ask.sort (a column's id) and ask.order ("up" or "down"); ask.filters (by
-- filter id: true or false for a tick, an option's id for a choice); ask.words (the text typed, "" for none);
-- ask.given (what the place was opened with, as Nav's press filter or Shell.Open gave it); ask.cursor (the name
-- Nav's press gave for where the cursor should land, or nil). read hands rows over through rows, at once or
-- later from a job, in as many pieces as it likes, the first screen first:
--   rows:Add(row)              one more row at the end
--   rows:Place(row, position)  a row that comes late, or moves: it is woven in at that position
--   rows:Remove(row)           a row that no longer belongs
--   rows:Changed(row)          a row's figures moved: it is worded again if it is in sight
--   rows:Land(row)             where the cursor should land (the cheapest listing, the held item)
--   rows:Final()               the order is final: the marks on the rows go, and an empty table says so
--   rows:Counted(id, text)     a count beside the filter of that id (below)
--   rows:Live()                false once the next ask or the screen's hiding has dropped this reading
-- Until rows:Final() every row is marked as not final. read may return a function: the shell calls it when the
-- next ask comes or the screen hides, so the reading's job is cancelled. Calls on rows after that do nothing.
--
-- A COLUMN is worded by cell(row, place). Two other kinds of column:
--   { id = "icon", kind = "icon", header = "", width = 48, cell = function(row, place) return texturePath end }
--       an icon column (one a view at most): its cell gives the path of a texture, "" or nil for none, drawn
--       40 by 40 at the left of the column's place
--   { id = "name", header = "Item", width = 244, sorts = "text", first = "up",
--     text = function(row, place) return NameOf(row) end, cell = ... }
--       a column sorted by its text: a press on its header puts the rows in hand in order by text(row, place),
--       compared as plain bytes ("up": A first), rows of the same text in the order they came, with no new
--       reading; rows handed over later take their place by their text, wherever the reading placed them. The
--       reading is asked in the view's own first sort meanwhile (ask.sort is never such a column). The text of
--       every row in hand is asked once while the sort holds: the one thing the table makes for rows out of sight
--
-- MARKS on a row, each asked only for a row in sight, as it is worded:
--   frame(row, place)    the name of the row's frame, nil for none. "gold": the gold outline of a deal
--   heading(row, place)  a heading row's words, nil for a row. A heading is a row the reading hands over like any
--                        other (rows:Add, :Place); it is drawn as its words across the row, the cursor passes
--                        over it, and no action, press or tooltip ever sees it
--   words(row, place, add)  the row's own words, each line through add(text): where beside gives a link, they are
--                        written under the item's tooltip, after the features' lines
--
-- A CHOICE declared with no label is drawn as its option alone ("All Categories"); with a label as "Seen: 1d".
-- A reading may hand a count for a tick or a choice: rows:Counted(id, text) draws it after the label or the
-- option chosen, "Last 7 Days (12 of 40)" for the text "12 of 40", until the next ask (nil takes it off).
--
-- A wrong declaration is an error at the call, so it is found as its file loads. Nav.Check, as the add-on
-- loads, fails where a place names a view nobody declared.
local GM = GuildMarket

local Views = {}

Views.COLUMNS_MOST = 10

local KINDS = { tick = true, choice = true, words = true }
local COLUMN_KINDS = { icon = true }

local views = {}

local function Fault(view, text)
  error("Views.Declare: the view \"" .. tostring(view.name) .. "\" " .. text, 3)
end

local function CheckColumns(view)
  local columns = view.columns
  if type(columns) ~= "table" or not columns[1] then
    Fault(view, "has no columns")
  end
  if #columns > Views.COLUMNS_MOST then
    Fault(view, "has more columns than a row has cells")
  end
  local byId, icons = {}, nil
  for i = 1, #columns do
    local column = columns[i]
    if type(column.id) ~= "string" or byId[column.id] then
      Fault(view, "has a column with no id, or an id twice")
    end
    if type(column.cell) ~= "function" then
      Fault(view, "has no cell function for its column \"" .. column.id .. "\"")
    end
    if type(column.width) ~= "number" then
      Fault(view, "has no width for its column \"" .. column.id .. "\"")
    end
    if column.kind ~= nil and not COLUMN_KINDS[column.kind] then
      Fault(view, "has a column \"" .. column.id .. "\" of no kind a table draws")
    end
    if column.kind == "icon" then
      if icons then
        Fault(view, "has two icon columns: \"" .. icons .. "\" and \"" .. column.id .. "\"")
      end
      icons = column.id
    end
    if column.sorts == "text" and type(column.text) ~= "function" then
      Fault(view, "sorts its column \"" .. column.id .. "\" by text with no text function")
    end
    byId[column.id] = column
  end
  local sort = view.sort
  if sort and not (byId[sort.column] and byId[sort.column].sorts) then
    Fault(view, "first sorts by \"" .. tostring(sort.column) .. "\", which is no sorting column of its own")
  end
end

local function CheckFilters(view)
  local byId = {}
  for i = 1, #(view.filters or {}) do
    local filter = view.filters[i]
    if type(filter.id) ~= "string" or byId[filter.id] then
      Fault(view, "has a filter with no id, or an id twice")
    end
    if not KINDS[filter.kind] then
      Fault(view, "has a filter \"" .. filter.id .. "\" that is no tick, choice or words")
    end
    if filter.kind == "choice" and not (type(filter.options) == "table" and filter.options[1]) then
      Fault(view, "has a choice \"" .. filter.id .. "\" with no options")
    end
    if filter.kind ~= "choice" and type(filter.label) ~= "string" then
      Fault(view, "has a filter \"" .. filter.id .. "\" with no label: only a choice is drawn by its option alone")
    end
    byId[filter.id] = true
  end
end

function Views.Declare(view)
  if type(view) ~= "table" or type(view.name) ~= "string" then
    error("Views.Declare takes a table with a name", 2)
  end
  if views[view.name] then
    Fault(view, "is declared already")
  end
  if type(view.read) ~= "function" then
    Fault(view, "has no reading: read = function(ask, rows)")
  end
  CheckColumns(view)
  CheckFilters(view)
  views[view.name] = view
end

function Views.Get(name)
  return views[name]
end

-- The names of every view declared, in order by name: for Nav.Check, which finds a view no place shows.
function Views.Names()
  local names = {}
  for name in pairs(views) do
    names[#names + 1] = name
  end
  table.sort(names)
  return names
end

GM.Views = Views
