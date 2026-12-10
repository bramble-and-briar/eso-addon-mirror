-- Views: where a feature declares a view, the table a place shows. To add a view, write one file under
-- features/<name>/ that calls Views.Declare once, as below, and name the view in a place of ui/Nav.lua.
--
--   Views.Declare({
--     name    = "market",
--     columns = {                               -- left to right, ten at most
--       { id = "name",  kind = "name", header = "Item",
--         cell = function(row, place) return ItemName(row) end },
--       { id = "price", header = "Price", sorts = true, first = "down",
--         cell = function(row, place) return Text.Gold(PriceOf(row)) end,
--         about = "The cheapest listing's price for one." },   -- what the column means, beside its header
--     },
--     frame   = function(row, place) return IsSuper(row) and "gold" or nil end,   -- a row's frame, or none
--     heading = function(row, place) return row == "all" and "All traders" or nil end,  -- a heading row's words
--     group   = function(row, place) return GroupOf(row) end,  -- a row's group: a line between two groups
--     words   = function(row, place, add) add("Bought 2 for 1.2K") end,   -- the row's words under its tooltip
--     sort    = { column = "price", order = "down" },     -- the order a first opening asks for
--     filters = {
--       { id = "deals", kind = "tick",   label = "Deals", default = true },
--       { id = "seen",  kind = "choice", label = "Seen",  default = "week",
--         options = { { id = "day", label = "1d" }, { id = "week", label = "7d" } } },
--       { id = "categories", kind = "set", label = "Category",
--         options = { { id = "gear", label = "Craftable Gear" }, { id = "motif", label = "Motifs" } } },
--       { id = "words", kind = "words",  label = "Search" },  -- the last filter, where a view has one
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
-- filter id: true or false for a tick, an option's id for a choice, for a set the ids of the options left out
-- joined by commas in the options' order, "" for none: Filters.LeftOut reads it); ask.words (the text typed, "" for
-- none);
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
-- A COLUMN is worded by cell(row, place). Its about is one or two plain sentences for a player who has never used
-- the add-on, saying what the column means and how to read its marks; the tooltip beside the table shows them,
-- under the header's words, while the cursor is on its header. Its KIND says what its cells hold, and the table
-- aligns it by its kind, one rule for every view (ui/TableDraw.lua's ALIGN; a view declares no alignment):
--   "name"    the row's name (the item, the trader, the guild): one a view at most, at the left as every list of
--             the game has it
--   "words"   other words (a state, a guild, a place)
--   "figure"  a number, a price, a time (the kind of a column that names none)
--   "symbol"  a lone mark (the Market's check mark)
--   "icon"    below
-- A column is as wide as its words (ui/TableWidths.lua): only an icon column declares a width.
-- Two other kinds of column:
--   { id = "icon", kind = "icon", header = "", width = 48, cell = function(row, place) return texturePath end }
--       an icon column (one a view at most): its cell gives the path of a texture, "" or nil for none, drawn
--       40 by 40 at the left of the column's place
--   { id = "name", kind = "name", header = "Item", sorts = "text", first = "up",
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
--   group(row, place)    the group a row belongs to, any value: a line is drawn along the top of a row whose group
--                        differs from the row's above, and the triggers jump from group to group as from heading to
--                        heading (ui/TableSections.lua). No row is added for it
--   words(row, place, add)  the row's own words, each line through add(text): where beside gives a link, they are
--                        written under the item's tooltip, after the features' lines
--
-- A CHOICE declared with no label is drawn as its option alone ("All Categories"); with a label as "Seen: 1d".
-- A SET is options the player leaves out, several at once: a press on it opens a list of its options under it,
-- where a press leaves one out or puts it back (at least one stays in). It is drawn "Category: All", "Category:
-- All but Motifs", "Category: 2 Left Out". Its value is text, so it is kept as any other choice is.
--   Filters.LeftOut(value, id)   whether a set's value leaves the option of that id out; it makes nothing, so a
--                                reading may ask it for each option
-- A row holds Filters.LABELS filters at the most, a set Filters.LINES options, and the words go last
-- (the search box sits at the row's end).
-- A reading may hand a count for a tick or a choice: rows:Counted(id, text) draws it after the label or the
-- option chosen, "Last 7 Days (12 of 40)" for the text "12 of 40", until the next ask (nil takes it off).
--
-- A wrong declaration is an error at the call, so it is found as its file loads. Nav.Check, as the add-on
-- loads, fails where a place names a view nobody declared.
local GM = GuildMarket

local Views = {}

local Filters = GM.Filters

Views.COLUMNS_MOST = 10

local KINDS = { tick = true, choice = true, set = true, words = true }
local COLUMN_KINDS = { name = true, words = true, figure = true, symbol = true, icon = true }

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
  local byId, icons, names = {}, nil, nil
  for i = 1, #columns do
    local column = columns[i]
    if type(column.id) ~= "string" or byId[column.id] then
      Fault(view, "has a column with no id, or an id twice")
    end
    if type(column.cell) ~= "function" then
      Fault(view, "has no cell function for its column \"" .. column.id .. "\"")
    end
    if column.kind == "icon" and type(column.width) ~= "number" then
      Fault(view, "has no width for its icon column \"" .. column.id .. "\"")
    end
    if column.kind ~= nil and not COLUMN_KINDS[column.kind] then
      Fault(view, "has a column \"" .. column.id .. "\" of no kind a table draws")
    end
    if column.align ~= nil then
      Fault(view, "aligns its column \"" .. column.id .. "\": a column is aligned by its kind")
    end
    if column.kind == "name" then
      if names then
        Fault(view, "has two name columns: \"" .. names .. "\" and \"" .. column.id .. "\"")
      end
      names = column.id
    end
    if column.kind == "icon" then
      if icons then
        Fault(view, "has two icon columns: \"" .. icons .. "\" and \"" .. column.id .. "\"")
      end
      icons = column.id
    end
    if column.about ~= nil and type(column.about) ~= "string" then
      Fault(view, "has an about for its column \"" .. column.id .. "\" that is no text")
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
  local count = #(view.filters or {})
  if count > Filters.LABELS then
    Fault(view, "has more filters than the filter row has places")
  end
  for i = 1, count do
    local filter = view.filters[i]
    if type(filter.id) ~= "string" or byId[filter.id] then
      Fault(view, "has a filter with no id, or an id twice")
    end
    if not KINDS[filter.kind] then
      Fault(view, "has a filter \"" .. filter.id .. "\" that is no tick, choice, set or words")
    end
    if (filter.kind == "choice" or filter.kind == "set") and not (type(filter.options) == "table" and filter.options[1]) then
      Fault(view, "has a " .. filter.kind .. " \"" .. filter.id .. "\" with no options")
    end
    if filter.kind == "set" and #filter.options > Filters.LINES then
      Fault(view, "has a set \"" .. filter.id .. "\" with more options than its list has lines")
    end
    if filter.kind == "words" and i ~= count then
      Fault(view, "has its words \"" .. filter.id .. "\" before another filter: the search box goes last")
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
  for _, mark in ipairs({ "frame", "heading", "group", "words" }) do
    if view[mark] ~= nil and type(view[mark]) ~= "function" then
      Fault(view, "has a " .. mark .. " that is no function")
    end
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
