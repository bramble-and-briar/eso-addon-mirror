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
--     reset   = { column = "seen", order = "down" },      -- optional: the order Reset Search puts the page in
--     filters = {
--       { id = "deals", kind = "tick",   label = "Deals", default = true,
--         about = "Shows only items with a deal." },          -- what the filter does, beside the page (below)
--       { id = "seen",  kind = "choice", label = "Seen",  default = "week",
--         options = { { id = "day", label = "1d" }, { id = "week", label = "7d" } } },
--       { id = "guilds", kind = "set", label = "Guild", stays = true,
--         options = { { id = "1", label = "Blue Guild" }, { id = "2", label = "Red Guild" } } },
--       Views.SEARCH,                           -- the search box, the last filter, where a view has one
--     },
--     stick   = "shoppingList",                 -- a tick of its own the left stick's click toggles (below)
--     read    = function(ask, rows) ... return cancel end,
--     empty   = "Nothing listed",               -- or function(ask) return text end, asked once the reading
--                                               -- has ended with no row: it can say why
--     reading = "Reading...",
--     beside  = function(row, place) return link, stack end, -- or: return nil, title, text (below)
--     get     = function(row, name) return value end,        -- what Nav's "row.<name>" reads from a row
--     status  = function(place) return line1, line2 end,     -- a view with no filters: two lines of words
--                                                            -- in the filter row's band (below)
--     left    = function() ... end,           -- its places were left a minute ago (ui/Left): nothing asks about its
--                                             -- rows, so what was held for them alone is let go (ItemReadings: Let)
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
-- Nav's press gave for where the cursor should land, or nil); ask.kept (true where the rows on show are the place's
-- own list, which stands until this reading's rows land: the place asked again, or its kept list put back at its
-- return, ui/Page.lua; a row on show is still worded and still read by get until then). read hands rows over through rows, at once or
-- later from a job, in as many pieces as it likes, the first screen first:
--   rows:Add(row)              one more row at the end
--   rows:Place(row, position)  a row that comes late, or moves: it is woven in at that position
--   rows:Remove(row)           a row that no longer belongs
--   rows:Changed(row)          a row's figures moved: it is worded again if it is in sight
--   rows:Land(row)             where the cursor should land (the cheapest listing, the held item)
--   rows:Same(fn)              told before Final where the place is asked again and its rows are numbered anew: fn(row) is
--                              what a row on show is numbered now (nil: none), so the cursor stays on it
--   rows:Final()               the order is final: the marks on the rows go, and an empty table says so
--   rows:Counted(id, text)     a count beside the filter of that id (below)
--   rows:Live()                false once the next ask or the screen's hiding has dropped this reading
-- Until rows:Final() every row is marked as not final. read may return a function: the shell calls it when the
-- next ask comes (with true where the place is asked again, its rows on show standing: ask.kept) or the screen hides, so
-- the reading's job is cancelled. Calls on rows after that do nothing.
--
-- A FILTER's about is one to three plain sentences for a player who has never used the add-on, saying what the
-- filter shows or hides and how to read its count; the tooltip beside the table shows them, under the filter's
-- label, while the cursor is on the filter. A text, or a function that returns one where the sentence carries a
-- figure of the moment (called as the tooltip is laid). A choice drawn with no label names its tooltip by `title`.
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
--   span(row, place)     words across a row of another kind among the view's rows, and its icon: the row is drawn
--                        as those words after the icon, no cell asked and no frame (ui/TableDraw.lua); nil for a
--                        row of the view's own kind. The cursor stops on it, its actions and tooltip see it
--   words(row, place, add)  the row's own words, each line through add(text): where beside gives a link, they are
--                        written under the item's tooltip, after the features' lines
--
-- A TICK may declare short words for the row (short = "Fast" for the label "Fast Sellers"): the row draws them, and
-- the log and the view's own sentences keep the label. A tick declared alone = true chooses the rows by itself (the
-- Market's Buy List and Shopping List: a list of the player's, James 2026-12-20: "The shopping list should be kind of
-- like a toggle that kind of ignores all the filters"): while it is on, the reading applies none of the other
-- filters, the words neither, and the row draws them dimmed, the search box too, their values kept as they were, so
-- turning it off gives back the page as it was; words typed while it is on turn it off, the search they ask for
-- shown; two such ticks are one choice of rows, so one turned on turns the other off.
-- A view may name one tick of its own as its STICK: the left stick's click (L3) toggles it from anywhere on the
-- page, its label on the strip, as a press on it in the row does.
-- A CHOICE declared with no label is drawn as its option alone ("All Categories"); with a label as "Seen: 1d".
-- A SET is options the player leaves out, several at once: a press on it opens a list of its options under it,
-- where a press leaves one out or puts it back (at least one stays in). It is drawn "Category: All", or with how
-- many are left out, "Category: -2" (its list and the log name them). Its value is text, so it is kept as any other
-- choice is.
--   Filters.LeftOut(value, id)   whether a set's value leaves the option of that id out; it makes nothing, so a
--                                reading may ask it for each option
-- An option of a set may name the id it was split from, was = "recipe": a value kept before the split that leaves
-- that id out opens with this option left out too (the Market's Recipes and Furnishing Plans).
-- A PANEL's filter (kind = "panel", with a label for the log) is a value the view's own panel sets: kept, reset and
-- handed in ask.filters as any filter, drawn nowhere on the row; its value is text, "" for none. An OPENER (kind =
-- "open": open = function() ... end, words = function(values) return text end) is drawn on the row as a dropdown
-- is, "Filters: 2", and a press on it runs open(); it holds no value (the Market's Filters).
-- A row holds Filters.LABELS filters at the most, a set Filters.LINES options, and the words go last
-- (the search box sits at the row's end).
-- The right stick's click (Reset Search, as the game's own trader names it) puts every filter back to its default
-- and empties the words, then puts the cursor in the search box; a filter declared with stays = true is left as it
-- is (the Market's categories: James, "I don't think it should mess with the categories"; the Relevant tick of
-- engine/Relevance, 2026-12-16: "R3 should not mess with the setting on any view where the user set it"). The words
-- always go.
-- The click is on the strip of every page with a search box, whatever is set; on a page with none, while it would
-- change something.
-- A reading may hand a count for a tick or a choice: rows:Counted(id, text) draws it after the label or the
-- option chosen, "Last 7 Days (12 of 40)" for the text "12 of 40", until the next ask (nil takes it off).
--
-- BESIDE: the tooltip at the right of the cursor's row. A row that is an item gives its link: the game's own
-- tooltip of it, with the add-on's price lines (features/tooltip), then the row's own words where the view declares
-- words(row, place, add), a line an add; so every page whose rows are items shows one tooltip, its figures and then
-- what that row is. A row that stands for a count of the item (a listing's stack, a sale's quantity, a record's
-- units) gives that count after the link: the tooltip's title says it ("Rosin (200)") and its prices are for it
-- (James, 2026-12-18: "the tooltip needs to show the quantity and stuff for that listing"); a row of no one count
-- (an item's whole market, a day's sales) gives the link alone. A row that is no item (a trader, a guild) gives
-- nil, a title and its words.
--
-- STATUS: a view that declares no filters may declare status(place) -> line1, line2: two lines of plain words
-- drawn where the filter row would be, with no cursor on them (the Scans: where his sales history and TSC's prices
-- stand). The page asks them as the place shows and at each Page.Again (ui/Page.lua), never per frame.
--
-- A wrong declaration is an error at the call, so it is found as its file loads. Nav.Check, as the add-on
-- loads, fails where a place names a view nobody declared.
local GM = GuildMarket

local Views = {}

local Filters = GM.Filters

Views.COLUMNS_MOST = 10
-- The search box as every page with one declares it, the last of its filters: one declaration, one sentence.
Views.SEARCH = { id = "words", kind = "words", label = "Search",
  about = "Shows only items whose name holds every word you type; part of a word is enough. Click the right stick to empty it and put the filters back as they were; a filter whose own words say Reset Search leaves it keeps your choice." }

local KINDS = { tick = true, choice = true, set = true, words = true, panel = true, open = true }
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
  local reset = view.reset
  if reset and not (byId[reset.column] and byId[reset.column].sorts and (reset.order == "up" or reset.order == "down")) then
    Fault(view, "resets its sort to \"" .. tostring(reset.column) .. "\", which is no sorting column of its own, or names no order")
  end
end

local function CheckFilters(view)
  local byId = {}
  local count, drawn = #(view.filters or {}), 0
  for i = 1, count do
    drawn = drawn + (view.filters[i].kind ~= "panel" and 1 or 0)
  end
  if drawn > Filters.LABELS then
    Fault(view, "has more filters than the filter row has places")
  end
  for i = 1, count do
    local filter = view.filters[i]
    if type(filter.id) ~= "string" or byId[filter.id] then
      Fault(view, "has a filter with no id, or an id twice")
    end
    if not KINDS[filter.kind] then
      Fault(view, "has a filter \"" .. filter.id .. "\" that is no tick, choice, set, words, panel or opener")
    end
    if (filter.kind == "choice" or filter.kind == "set") and not (type(filter.options) == "table" and filter.options[1]) then
      Fault(view, "has a " .. filter.kind .. " \"" .. filter.id .. "\" with no options")
    end
    if filter.kind == "set" and #filter.options > Filters.LINES then
      Fault(view, "has a set \"" .. filter.id .. "\" with more options than its list has lines")
    end
    if filter.kind == "open" and type(filter.open) ~= "function" then
      Fault(view, "has an opener \"" .. filter.id .. "\" with no open function")
    end
    if filter.kind == "words" and i ~= count then
      Fault(view, "has its words \"" .. filter.id .. "\" before another filter: the search box goes last")
    end
    if filter.stays ~= nil and (filter.stays ~= true or filter.kind == "words") then
      Fault(view, "has a filter \"" .. filter.id .. "\" whose stays is no true, or words that stay: the click empties them")
    end
    if filter.alone ~= nil and (filter.alone ~= true or filter.kind ~= "tick") then
      Fault(view, "has a filter \"" .. filter.id .. "\" whose alone is no true, or is no tick: only a tick chooses the rows alone")
    end
    if filter.short ~= nil and (filter.kind ~= "tick" or type(filter.short) ~= "string") then
      Fault(view, "has a filter \"" .. filter.id .. "\" whose short is no text, or is no tick: only a tick has short words")
    end
    if filter.kind ~= "choice" and type(filter.label) ~= "string" then
      Fault(view, "has a filter \"" .. filter.id .. "\" with no label: only a choice is drawn by its option alone")
    end
    if filter.about ~= nil and type(filter.about) ~= "string" and type(filter.about) ~= "function" then
      Fault(view, "has an about for its filter \"" .. filter.id .. "\" that is no text and no function")
    end
    if filter.about ~= nil and type(filter.label or filter.title) ~= "string" then
      Fault(view, "has an about for its filter \"" .. filter.id .. "\", which has no label and no title to head it")
    end
    byId[filter.id] = filter.kind
  end
  if view.stick ~= nil and byId[view.stick] ~= "tick" then
    Fault(view, "names \"" .. tostring(view.stick) .. "\" as its stick, which is no tick of its own")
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
  if view.status ~= nil and (type(view.status) ~= "function" or view.filters and view.filters[1]) then
    Fault(view, "has a status that is no function, or status and filters: they share the band above the table")
  end
  for _, mark in ipairs({ "frame", "heading", "group", "span", "words", "left" }) do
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
