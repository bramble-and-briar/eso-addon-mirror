-- Page: one place of Nav on the screen's parts. It gives the table the view's columns, the filter row the view's
-- filters with the choices kept for the place, asks the view's reading, and puts the place's buttons on the
-- strip: the primary button (a press on a row, a sort on a header, a filter's press), the triggers (the first row
-- of the next section or of this one, Table:Section; with no sections, the last and the first row), the right
-- stick's click (Clear Filters: every filter and the words back to the view's
-- defaults, as at the game's own trader, and the cursor to the search box) and the place's actions. It knows no place by name: everything comes from the place's line
-- in Nav and the view a feature declared.
--
--   Page.Start(screen)         makes the table and the filter row on the screen control of that name; once
--   Page.Enter(place, entry, take, pressed)   shows a place. place is Nav's line; entry is the opening:
--                              entry.given (what the place was opened with), entry.cursor (Nav's word for where
--                              the cursor lands, which the reading hears), entry.seek (a row to land on, which
--                              wins over the word: Back to a place returns to his row). take(undo) records each thing
--                              taken, so the shell gives it back. pressed(row) is called for a press on a row
--                              where the place has a `press`
--   Page.Row()                 the row under the cursor; nil with none, or while the cursor is off the rows
--   Page.Under()               the row the cursor is on or will return to (from the headers or the filters)
--   Page.Again(cursor)         asks the reading again with the same sort, filters and words; the cursor and the
--                              window stay, or with cursor "top" the table shows its top
--   Page.Relay()               lays again, at once, what the page last laid beside the screen (a header's sentence,
--                              a row's tooltip), after another's layout took its place there; clears it where the
--                              page has laid nothing
--   Page.Kept(place, into)     fills into[id], for each filter of the place's view, with what is kept for it there:
--                              the choice kept, the words typed this session; nil where none (the filter's
--                              default). Returns into
--   Page.Keep(place, values)   keeps values[id] for each filter of the place's view as if he had chosen it there
--                              (nil takes the choice back); the place's next opening shows them
--   Page.Vertical(n)           the pad, down for n over 0: the rows, above them the headers, above those the
--   Page.Side(n)               filters; aside, a header or a filter, and right from a row the search box with
--                              the keyboard open (down returns to the row). True where the cursor moved
--
-- Where the cursor stands as a reading's rows come (Table:Begin): a place opened lands on its row (entry.seek,
-- else where the reading lands it, else the first row); a new list (a sort, by a reading or by a column's text, a
-- filter, the words) shows its top with the cursor on its first row; the place asked again (Page.Again) leaves
-- the cursor and the window where they stand.
--
-- The sort is kept in Choices under the place's name as "sort" and "order"; a tick or a choice as "filter <id>".
-- A column sorted by its text (sorts = "text") is the table's to order: a press on its header asks no reading,
-- and a reading is asked in the view's own first sort meanwhile. A count a reading hands (rows:Counted) is drawn
-- on the filter row until the next ask. Beside the cursor's row: where the view's beside gives a link and the view
-- has words, the row's words are written under the item's tooltip (one line of the tooltips' for the screen). Beside
-- a header: the column's header and its sentence (the column's about). Either is laid once the cursor has rested
-- (Tooltips.Rest), never for each row a held D-pad passes, nor again for the row it already shows.
-- The words typed are kept for the session by place; a place opened with given.words starts from those.
-- A reading that throws is caught: the table shows the view's empty text and the screen stays up.
local GM = GuildMarket
local Log = GM.Log
local Guard = GM.Guard
local Input = GM.Input
local Tooltips = GM.Tooltips
local Choices = GM.Choices
local Views = GM.Views
local Actions = GM.Actions
local Table = GM.Table
local Filters = GM.Filters

local Page = {}

local ROWS = 13             -- the rows in sight: Screen.xml's Rows, 13 of 52 high
local READING, EMPTY = "Reading...", "Nothing to show"

local tbl, filters = nil, nil
local typed = {}            -- by place name: the words typed there this session
local values = {}           -- scratch: the filter values a place opens with
local band = "table"        -- where the cursor is: "table" (rows and headers) or "filters"
local now = nil             -- the place on show: { place, entry, view, sort, order, cancel, words, first, pressed }
local refresh = nil         -- refreshes the page's own buttons
local besideRow, besideLink = nil, nil   -- the row whose words go under the tooltip of that link
local laid, laidRow, laidHeader = false, nil, nil   -- what the page last laid beside the screen, for Page.Relay
local listOff, listAgain = nil, nil       -- takes a set's list's buttons and layer off; refreshes its buttons

local function Column(view, id)
  for i = 1, #view.columns do
    if view.columns[i].id == id then
      return view.columns[i]
    end
  end
  return nil
end

local function EmptyText(view, ask)
  if type(view.empty) == "function" then
    local ran, text = Guard.Call("the empty text of the view " .. view.name, view.empty, ask)
    return ran and text or EMPTY
  end
  return view.empty or EMPTY
end

local function Counted(id, text)
  filters:Counted(id, text)
end

-- The sort the reading is asked in: the place's, unless that is a column the table orders by its text.
local function ReadSort(view)
  local column = now.sort and Column(view, now.sort)
  if column and column.sorts == "text" then
    return view.sort and view.sort.column, view.sort and view.sort.order or "down"
  end
  return now.sort, now.order
end

-- Asks the view's reading; `cursor` is where the cursor stands as its rows come: "row" (a place opened), "top" (a
-- new list: a sort, a filter, the words) or "kept" (Page.Again: the cursor and the window stay where they stand).
local function Ask(cursor)
  if now.cancel then
    Guard.Call("a reading's cancel", now.cancel)
    now.cancel = nil
  end
  local view, entry = now.view, now.entry
  local chosen = {}
  for id, value in pairs(filters:Values()) do
    chosen[id] = value
  end
  local sort, order = ReadSort(view)
  local ask = { sort = sort, order = order, filters = chosen, given = entry.given, place = entry,
    words = now.words and chosen[now.words] or "", cursor = now.first and entry.seek == nil and entry.cursor or nil }
  -- Asked again in the same place (a sort, a filter, Page.Again), the rows on show stand until the new ones come.
  local again = not now.first
  now.first = false
  filters:Uncounted()
  local rows = tbl:Begin({ reading = view.reading or READING, counted = Counted, empty = function()
    return EmptyText(view, ask)
  end }, { keep = again, cursor = cursor, row = entry.seek })
  local ran, cancel = Guard.Call("the reading of the view " .. view.name, view.read, ask, rows)
  if not ran then
    rows:Final()
  elseif type(cancel) == "function" then
    now.cancel = cancel
  end
end

local function Sort(id)
  if id == now.sort then
    now.order = now.order == "up" and "down" or "up"
  else
    now.sort, now.order = id, Column(now.view, id).first or "down"
  end
  Choices.Set(now.place.name, "sort", now.sort)
  Choices.Set(now.place.name, "order", now.order)
  tbl:Sorted(now.sort, now.order)
  if Column(now.view, id).sorts ~= "text" then
    Ask("top")
  end
end

local function Primary()
  if band == "filters" then
    filters:Press()
    return
  end
  local header = tbl:Header()
  if header then
    Sort(header)
    return
  end
  local row = tbl:Row()
  if row ~= nil and now.place.press then
    now.pressed(row)
  end
end

local function PrimaryName()
  if band == "filters" then
    return "Select"
  elseif tbl:Header() then
    return "Sort"
  end
  return now.place.press and now.place.press.label or "Open"
end

local function PrimaryShown()
  if band == "filters" then
    return filters:Count() > 0
  end
  return tbl:Header() ~= nil or (tbl:Row() ~= nil and now.place.press ~= nil)
end

local Clear, SetBand

local SPECS = {
  { button = "primary", name = PrimaryName, shown = PrimaryShown, run = Primary },
  { button = "right stick", name = "Clear Filters", shown = function() return filters:Count() > 0 end,
    run = function() Clear() end },
  { button = "left trigger", silent = true, run = function() tbl:Section(-1) end },
  { button = "right trigger", silent = true, run = function() tbl:Section(1) end },
}

local function Beside(row)
  local view = now.view
  if row == nil or not view.beside then
    Tooltips.Clear()
    return
  end
  local ran, link, title, text = Guard.Call("the tooltip of the view " .. view.name, view.beside, row, now.entry)
  besideRow, besideLink = nil, nil
  if ran and link then
    if view.words then
      besideRow, besideLink = row, link
    end
    Tooltips.Beside(link)
  elseif ran and title then
    Tooltips.Words(title, text)
  else
    Tooltips.Clear()
  end
end

-- Beside a column's header: its words and the sentence its view declared for it (about), so a player new to the
-- add-on can read what the column means; nothing where it has none.
local function About(id)
  local column = Column(now.view, id)
  besideRow, besideLink = nil, nil
  if column and column.about then
    Tooltips.Words(column.header, column.about)
  else
    Tooltips.Clear()
  end
end

-- The tooltip beside, laid once the cursor rests (Tooltips.Rest): a header's sentence, a row's tooltip, or none.
local function Lay(row, header)
  if not now then
    return
  end
  laid, laidRow, laidHeader = true, row, header
  if header then
    About(header)
  else
    Beside(row)
  end
end

local Moved, StopRest = Tooltips.Rest("the table's cursor", Lay)

-- The buttons follow the cursor at once; the tooltip beside follows it once it rests, and a cursor on nothing
-- clears it at once. A page read again under a still cursor leaves the tooltip as it is, unless the words of the
-- cursor's own row changed (`changed`): then it is laid once more, after the rest.
local function OnCursor(row, header, changed)
  if now then
    Actions.Refresh()
    refresh()
    if row == nil and header == nil then
      StopRest()
      laid = false
      Beside(nil)
    else
      if changed then
        StopRest()
      end
      Moved(row, header)
    end
  end
end

-- One line for the export at each change of the filters, and at each click of the right stick: the place, how,
-- and every filter's choice in words.
-- The rows it matches are the table's next "has its N rows" line (the ask is "top").
local function Said(how)
  Log.Add("ui", "the filters at %s %s: %s", now.place.name, how, filters:Said())
end

local function OnFilter(id, value)
  Said("changed (" .. id .. ")")
  if id == now.words then
    typed[now.place.name] = value
  else
    Choices.Set(now.place.name, "filter " .. id, value)
  end
  Ask("top")
end

-- A filter's list open: its own buttons over the strip's, as the game's own dropdowns set the strip aside
-- (Input.Layer): in a set's, the primary leaves out or puts back the option under the cursor; in a choice's it picks
-- it and the list closes. Back closes the list and stays on the page, a choice unchanged.
local LIST = {
  { button = "primary", name = function() return filters:Choosing() and "Select" or filters:Picked() and "Put Back" or "Leave Out" end,
    run = function()
      filters:Press()
      if listAgain then
        listAgain()             -- (none once a choice's pick has closed the list)
      end
    end },
  { button = "back", name = function() return filters:Choosing() and "Back" or "Done" end, run = function() filters:Close() end },
}

local function OnList(open)
  if open and not listOff then
    if Input.Layers() > 0 then
      Log.Add("ui", "a filter's list opened while the strip's buttons are set aside by another (%s layers)", Input.Layers())
    end
    local layer, pop = Input.Layer()
    local undo, again = Input.Buttons("a filter's list", LIST, layer)
    listOff, listAgain = function()
      undo()
      pop()
    end, again
  elseif not open and listOff then
    local off = listOff
    listOff, listAgain = nil, nil
    off()
  end
end

-- The right stick's click (James: "When I click R3 to clear the filters, it should focus the search box"): every
-- filter and the words back to the view's defaults, the kept choices taken back, and one reading asked as for any
-- filter's change (none where nothing was set); then, from a row, a header or a filter alike, the cursor on the
-- search box with the keyboard open (filters:Search, as D-pad right from a row), where the page has one. The
-- table shows its top. One line: the filters as they now stand, and where the cursor went from.
function Clear()
  local from = band == "filters" and "a filter" or tbl:Header() and "a header" or "a row"
  local cleared = filters:Clear()
  if cleared then
    typed[now.place.name] = nil
    for i = 1, #(now.view.filters or {}) do
      Choices.Set(now.place.name, "filter " .. now.view.filters[i].id, nil)
    end
  end
  local searching = filters:Search()
  if searching then
    SetBand("filters")
  end
  Said((cleared and "cleared" or "had nothing to clear") .. ", the cursor from " .. from
    .. (searching and " to the search box" or ", which stays: the page has no search box"))
  if cleared then
    Ask("top")
  end
end

function SetBand(to)
  band = to
  filters:Focus(to == "filters")
  tbl:Focus(to == "table")
  if refresh then
    refresh()
  end
end

-- The values the place's filters open with: what the opening gave by the filter's id (a row handing the page it
-- opens a Period, Nav's press filter), else what was chosen there; for the words what the opening gave, else
-- what was typed there this session. A value given is not kept as his choice.
local function Opening(place, view, entry)
  for id in pairs(values) do
    values[id] = nil
  end
  now.words = nil
  for i = 1, #(view.filters or {}) do
    local filter = view.filters[i]
    if filter.kind == "words" then
      now.words = filter.id
      values[filter.id] = entry.given and entry.given.words or typed[place.name]
    elseif entry.given and entry.given[filter.id] ~= nil then
      values[filter.id] = entry.given[filter.id]      -- the opening names this filter's value: for this opening
    else
      values[filter.id] = Choices.Get(place.name, "filter " .. filter.id, nil)
    end
  end
  return values
end

-- The row's words under the tooltip beside it: only for the link laid out there for the cursor's row.
local function RowWords(itemLink, add)
  if besideLink ~= nil and itemLink == besideLink and now and now.view.words then
    now.view.words(besideRow, now.entry, add)
  end
end

local function Leave()
  filters:Close()
  if now and now.cancel then
    Guard.Call("a reading's cancel", now.cancel)
  end
  besideRow, besideLink = nil, nil
  laid, laidRow, laidHeader = false, nil, nil
  now, refresh = nil, nil
  tbl:Stop()
  StopRest()
  Tooltips.Clear()
end

function Page.Start(screen)
  tbl = Table.New({ screen = screen, rows = ROWS })
  filters = Filters.New({ screen = screen })
  tbl:Heard(OnCursor)
  filters:Heard(OnFilter)
  filters:Listed(OnList)
  Tooltips.Lines("the words of the row beside", RowWords)
end

function Page.Enter(place, entry, take, pressed)
  local view = Views.Get(place.view)
  if not view then
    error("the place \"" .. tostring(place.name) .. "\" shows a view nobody declared", 2)
  end
  now = { place = place, entry = entry, view = view, cancel = nil, words = nil, first = true, pressed = pressed }
  local sort = Choices.Get(place.name, "sort", view.sort and view.sort.column)
  local column = sort and Column(view, sort)
  if column and column.sorts then
    now.sort, now.order = sort, Choices.Get(place.name, "order", view.sort and view.sort.order or "down")
  elseif view.sort then
    now.sort, now.order = view.sort.column, view.sort.order or "down"
  end
  take(Leave)
  tbl:Columns(view.columns, entry, view)
  tbl:Sorted(now.sort, now.order)
  take(filters:Show(view.filters or {}, Opening(place, view, entry)))
  SetBand("table")
  local off
  off, refresh = Input.Buttons("page", SPECS)
  take(off)
  -- The reading is asked for first: it empties the table of the rows of the place before, so the actions are
  -- never asked about a row of another view.
  Ask("row")
  take(Actions.Show(place.actions, entry, Page.Row))
end

function Page.Row()
  return now and band == "table" and tbl:Row() or nil
end

function Page.Under()
  return now and tbl:Under() or nil
end

function Page.Again(cursor)
  if now then
    Ask(cursor == "top" and "top" or "kept")
  end
end

function Page.Relay()
  if not (now and laid) then
    Tooltips.Clear()
  elseif laidHeader then
    About(laidHeader)
  else
    Beside(laidRow)
  end
end

function Page.Kept(place, into)
  local list = Views.Get(place.view).filters or {}
  for i = 1, #list do
    local id = list[i].id
    if list[i].kind == "words" then
      into[id] = typed[place.name]
    else
      into[id] = Choices.Get(place.name, "filter " .. id, nil)
    end
  end
  return into
end

function Page.Keep(place, values)
  local list = Views.Get(place.view).filters or {}
  for i = 1, #list do
    local id = list[i].id
    if list[i].kind == "words" then
      typed[place.name] = values[id]
    else
      Choices.Set(place.name, "filter " .. id, values[id])
    end
  end
end

function Page.Vertical(n)
  if not now then
    return false
  end
  if band == "filters" then
    if filters:Listing() then
      local moved = filters:Vertical(n)
      if listAgain then
        listAgain()
      end
      return moved
    end
    if n > 0 then
      SetBand("table")
      return true
    end
    return false
  end
  if tbl:Step(n) then
    return true
  end
  if n < 0 and filters:Count() > 0 then
    SetBand("filters")
    return true
  end
  return false
end

function Page.Side(n)
  if not now then
    return false
  end
  if band == "filters" then
    return filters:Side(n)
  end
  -- D-pad right on a row (not on the headers): to the search box, the keyboard open, as the old add-on did; D-pad
  -- down from the filter row returns to the row, which the table kept.
  if n > 0 and tbl:Header() == nil and filters:Search() then
    SetBand("filters")
    return true
  end
  return tbl:Side(n)
end

GM.Page = Page
