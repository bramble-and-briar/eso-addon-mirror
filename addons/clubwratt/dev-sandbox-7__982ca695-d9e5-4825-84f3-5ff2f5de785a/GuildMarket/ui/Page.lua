-- Page: one place of Nav on the screen's parts. It gives the table the view's columns, the filter row the view's
-- filters with the choices kept for the place, asks the view's reading, and puts the place's buttons on the
-- strip: the primary button (a press on a row, a sort on a header, a filter's press), the triggers (the first
-- and the last row) and the place's actions. It knows no place by name: everything comes from the place's line
-- in Nav and the view a feature declared.
--
--   Page.Start(screen)         makes the table and the filter row on the screen control of that name; once
--   Page.Enter(place, entry, take, pressed)   shows a place. place is Nav's line; entry is the opening:
--                              entry.given (what the place was opened with), entry.cursor (Nav's word for where
--                              the cursor lands), entry.seek (a row to land on). take(undo) records each thing
--                              taken, so the shell gives it back. pressed(row) is called for a press on a row
--                              where the place has a `press`
--   Page.Row()                 the row under the cursor; nil with none, or while the cursor is off the rows
--   Page.Under()               the row the cursor is on or will return to (from the headers or the filters)
--   Page.Again()               asks the reading again with the same sort, filters and words
--   Page.Vertical(n)           the pad, down for n over 0: the rows, above them the headers, above those the
--   Page.Side(n)               filters; aside, a header or a filter. True where the cursor moved
--
-- The sort is kept in Choices under the place's name as "sort" and "order"; a tick or a choice as "filter <id>".
-- A column sorted by its text (sorts = "text") is the table's to order: a press on its header asks no reading,
-- and a reading is asked in the view's own first sort meanwhile. A count a reading hands (rows:Counted) is drawn
-- on the filter row until the next ask. Beside the cursor's row: where the view's beside gives a link and the view
-- has words, the row's words are written under the item's tooltip (one line of the tooltips' for the screen).
-- The words typed are kept for the session by place; a place opened with given.words starts from those.
-- A reading that throws is caught: the table shows the view's empty text and the screen stays up.
local GM = GuildMarket
local Guard = GM.Guard
local Input = GM.Input
local Tooltips = GM.Tooltips
local Choices = GM.Choices
local Views = GM.Views
local Actions = GM.Actions
local Table = GM.Table
local Filters = GM.Filters

local Page = {}

local ROWS = 12
local READING, EMPTY = "Reading...", "Nothing to show"

local tbl, filters = nil, nil
local typed = {}            -- by place name: the words typed there this session
local values = {}           -- scratch: the filter values a place opens with
local band = "table"        -- where the cursor is: "table" (rows and headers) or "filters"
local now = nil             -- the place on show: { place, entry, view, sort, order, cancel, words, first, pressed }
local refresh = nil         -- refreshes the page's own buttons
local besideRow, besideLink = nil, nil   -- the row whose words go under the tooltip of that link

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

local function Ask()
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
    words = now.words and chosen[now.words] or "", cursor = now.first and entry.cursor or nil }
  now.first = false
  filters:Uncounted()
  local rows = tbl:Begin({ reading = view.reading or READING, counted = Counted, empty = function()
    return EmptyText(view, ask)
  end })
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
    Ask()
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

local SPECS = {
  { button = "primary", name = PrimaryName, shown = PrimaryShown, run = Primary },
  { button = "left trigger", silent = true, run = function() tbl:Jump("first") end },
  { button = "right trigger", silent = true, run = function() tbl:Jump("last") end },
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

local function OnCursor(row)
  if now then
    Actions.Refresh()
    refresh()
    Beside(row)
  end
end

local function OnFilter(id, value)
  if id == now.words then
    typed[now.place.name] = value
  else
    Choices.Set(now.place.name, "filter " .. id, value)
  end
  Ask()
end

local function SetBand(to)
  band = to
  filters:Focus(to == "filters")
  tbl:Focus(to == "table")
  if refresh then
    refresh()
  end
end

-- The values the place's filters open with: what was chosen there, and for the words what the opening gave,
-- else what was typed there this session.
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
  if now and now.cancel then
    Guard.Call("a reading's cancel", now.cancel)
  end
  besideRow, besideLink = nil, nil
  now, refresh = nil, nil
  tbl:Stop()
  Tooltips.Clear()
end

function Page.Start(screen)
  tbl = Table.New({ screen = screen, rows = ROWS })
  filters = Filters.New({ screen = screen })
  tbl:Heard(OnCursor)
  filters:Heard(OnFilter)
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
  tbl:Seek(entry.seek)
  take(filters:Show(view.filters or {}, Opening(place, view, entry)))
  SetBand("table")
  local off
  off, refresh = Input.Buttons("page", SPECS)
  take(off)
  -- The reading is asked for first: it empties the table of the rows of the place before, so the actions are
  -- never asked about a row of another view.
  Ask()
  take(Actions.Show(place.actions, entry, Page.Row))
end

function Page.Row()
  return now and band == "table" and tbl:Row() or nil
end

function Page.Under()
  return now and tbl:Under() or nil
end

function Page.Again()
  if now then
    Ask()
  end
end

function Page.Vertical(n)
  if not now then
    return false
  end
  if band == "filters" then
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
  return tbl:Side(n)
end

GM.Page = Page
