-- Page: one place of Nav on the screen's parts. It gives the table the view's columns, the filter row the view's
-- filters with the choices kept for the place, asks the view's reading, and puts the place's buttons on the
-- strip: the primary button (a press on a row, a sort on a header, a filter's press), the triggers (the first row
-- of the next section or of this one, Table:Section; with no sections, the last and the first row), the right
-- stick's click (Reset Search: every filter and the words back to the view's
-- defaults, as at the game's own trader, and the cursor to the search box), the left stick's click where the view
-- names a stick (Views: the tick it toggles, by its label) and the place's actions; D-pad Left on a row opens the
-- row's Actions list where the place has a `menu` (Actions.Menu). It knows no place by name: everything comes from
-- the place's line in Nav and the view a feature declared.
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
--   Page.Again(cursor)         asks the view's status lines again, at once, and the reading again with the same
--                              sort, filters and words; the cursor and the
--                              window stay, or with cursor "top" the table shows its top. Asked while a reading
--                              is under way and alive, it follows that reading's landing (with "top", it reads
--                              at once); behind a reading that ended without landing, it reads at once
--   Page.Passing()             the place is about to be left for another: its card beside stays for the next
--   Page.Relay()               lays again, at once, what the page last laid beside the screen (a header's sentence,
--                              a row's tooltip), after another's layout took its place there; clears it where the
--                              page has laid nothing
--   Page.Kept(place, into)     fills into[id], for each filter of the place's view, with what is kept for it there:
--                              the choice kept, the words typed this session; nil where none (the filter's
--                              default). Returns into
--   Page.Keep(place, values)   keeps values[id] for each filter of the place's view as if he had chosen it there
--                              (nil takes the choice back); the place's next opening shows them
--   Page.Set(values, box)      on the place on show: each filter values names set to it as if he had chosen it
--                              (a panel's own filters, the words, the ticks: the Market's Filters), kept, and
--                              one reading asked, the table at its top. With `box`, the cursor to the search box
--                              as Reset Search puts it there, so the search set reads as one typed (a saved
--                              search's Show Items)
--   Page.Vertical(n)           the pad, down for n over 0, one stop at a time: the rows, above them the headers,
--   Page.Side(n)               above those the filters; down from the filters lands on the headers however the
--                              cursor came there, and the next down on the row the table kept. Aside, a header or
--                              a filter, right from a row the search box with the keyboard open, and left from a
--                              row the row's Actions list where one of the place's menu entries shows for it. True
--                              where the cursor moved or the list opened
--
-- Where the cursor stands as a reading's rows come (Table:Begin): a place opened lands on its row (entry.seek,
-- else where the reading lands it, else the first row); a new list (a sort, by a reading or by a column's text, a
-- filter, the words) shows its top with the cursor on its first row; the place asked again (Page.Again) leaves
-- the cursor and the window where they stand.
--
-- Kept. A place whose line in Nav says `keep` (the Market) has its last list kept as it is left for another place
-- (Table:Keep): Back from a page opened over it, or its tab again, shows that list at once as it stood, the cursor
-- and the window where he left them (Table:Return), and reads it again behind it: the fresh list lands whole in its
-- place, the cursor on its row ("kept"). Only where it is still the list he asked for: the same place, opened with
-- the same, the same sort, filters and words; else the place is read as at any opening. Until the fresh list lands
-- no press acts on a row (Page.Row is nil, as before any list lands), so nothing costs gold or changes his lists on
-- a row the reading has not confirmed: the primary button, the row's Actions list and the place's actions stand on
-- the strip for the row drawn under the cursor, beside its tooltip, and a press of one is held and acted on that row
-- once the fresh list lands (ui/Actions.lua: Held). Any other leaving lets the list go.
-- (James, 2026-12-13: "Yes build the instant market".)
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
-- A view's status lines (Views: status) are drawn in the filter row's band (Screen.xml's Status), asked as the
-- place shows and at each Page.Again, never per frame; the band is hidden on a view with none.
-- Reading on. A view that declares more(place, left) hands a list a part at a time (the Market): each step of the
-- cursor down, by the pad or a trigger, tells it how many rows stand below the cursor's, and it may hand more rows
-- through the reading's handle, under the cursor and the window as any rows woven in.
local GM = GuildMarket
local Log = GM.Log
local Guard = GM.Guard
local Input = GM.Input
local Tooltips = GM.Tooltips
local Choices = GM.Choices
local Views = GM.Views
local Left = GM.Left
local Actions = GM.Actions
local Nav = GM.Nav
local Table = GM.Table
local Filters = GM.Filters
local Events = GM.Events
local Controls = GM.Controls
local Clock = GM.Clock

local Page = {}

local ROWS = 13             -- the rows in sight: Screen.xml's Rows, 13 of 52 high
local READING, EMPTY = "Reading...", "Nothing to show"

local tbl, filters = nil, nil
local status = nil          -- the band of the status lines (Screen.xml's Status) and its two lines
local typed = {}            -- by place name: the words typed there this session
local values = {}           -- scratch: the filter values a place opens with
local band = "table"        -- where the cursor is: "table" (rows and headers) or "filters"
local now = nil             -- the place on show: { place, entry, view, sort, order, cancel, words, first, pressed, again }
local refresh = nil         -- refreshes the page's own buttons
local besideRow, besideLink = nil, nil   -- the row whose words go under the tooltip of that link
local laid, laidRow, laidHeader = false, nil, nil   -- what the page last laid beside the screen, for Page.Relay
local listOff, listAgain = nil, nil       -- takes a set's list's buttons and layer off; refreshes its buttons
local passing = false      -- the place is left for another (Page.Passing): the card beside stays for it
local follow, unfollow = nil, nil   -- the place asked again once the reading under way has landed (Page.Again)
local kept = { place = nil, given = nil, asked = nil, ms = 0 }   -- the list the table keeps (Kept, below): its ask
local unsure = false       -- the list on show is the one kept, its reading again not landed: no row is pressed

-- The row drawn under the cursor, confirmed or not (Kept, above); nil with none, or off the table's band.
local function Seen() return now and band == "table" and tbl:Row() or nil end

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

-- A count a reading hands: drawn after its filter; where the filter is declared `told`, said in the log once more
-- as it changes (one ui U15 line, so an export shows the count beside the rows on screen).
local told = {}
local function Counted(id, text)
  filters:Counted(id, text)
  local list = now.view.filters or {}
  for i = 1, #list do
    if list[i].id == id and list[i].told and text and told[now.place.name] ~= text then
      told[now.place.name] = text
      Log.Add("ui U15", "the filters at %s: %s on (%s), %s", now.place.name, list[i].label, text, filters:Said())
    end
  end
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
local Landed, Near

local function Ask(cursor)
  now.again = false             -- (this ask reads what an ask held back would have)
  if now.cancel then
    Guard.Call("a reading's cancel", now.cancel, cursor == "kept")
    now.cancel = nil
  end
  local view, entry = now.view, now.entry
  local chosen = {}
  for id, value in pairs(filters:Values()) do
    chosen[id] = value
  end
  local sort, order = ReadSort(view)
  local ask = { sort = sort, order = order, filters = chosen, given = entry.given, place = entry,
    words = now.words and chosen[now.words] or "", cursor = now.first and entry.seek == nil and entry.cursor or nil,
    kept = cursor == "kept" }
  -- The rows on show stand until the new ones land whole (ui/Table.lua's Landing).
  now.first = false
  filters:Uncounted()
  local rows = tbl:Begin({ reading = view.reading or READING, counted = Counted, landed = Landed, empty = function()
    return EmptyText(view, ask)
  end }, { cursor = cursor, row = entry.seek })
  local ran, cancel = Guard.Call("the reading of the view " .. view.name, view.read, ask, rows)
  if not ran then
    rows:Final()
  elseif type(cancel) == "function" then
    now.cancel = cancel
  end
end

-- A reading's rows have landed: the place asked again meanwhile is read now, at the next frame (out of the reading's
-- own call, which may still be ending).
function Landed()
  if unsure and now then
    unsure = false             -- the kept list's reading has landed: its rows are pressed again (Kept, above)
    refresh()
    Actions.Refresh()
  end
  if now and now.again then
    follow(0)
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

-- The press for a row: its kind's where the place names one (Nav: kinds), else the place's.
local function Press(row)
  return Nav.Press(now.place, row, now.view)
end

local function PrimaryName()
  if band == "filters" then
    return "Select"
  elseif tbl:Header() then
    return "Sort"
  end
  local press = Press(Seen())
  return press and press.label or "Open"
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
  Actions.Press(PrimaryName(), function(row) return row ~= nil and Press(row) ~= nil end, now.pressed)   -- (Kept, above)
end

local function PrimaryShown()
  if band == "filters" then
    return filters:Count() > 0
  end
  local row = Seen()
  return tbl:Header() ~= nil or (row ~= nil and Press(row) ~= nil)
end

local Reset, Resorts, SetBand

-- The cursor stepped down (Reading on, above): the view hears how many rows are left below it.
function Near()
  local left = now and now.view.more and tbl:Left()
  if left then Guard.Call("the view's rows read on", now.view.more, now.entry, left) end
end

-- The left stick's click: the tick the view names as its stick (Views), by its label, toggled from anywhere on the
-- page as a press on it in the row toggles it; nothing where the view names none or its row does not hold it.
local function StickLabel()
  local id = now.view.stick
  for i = 1, #(now.view.filters or {}) do
    if now.view.filters[i].id == id then
      return now.view.filters[i].label
    end
  end
  return nil
end

-- The row's Actions list. D-pad Left on a row opens it, and the strip says so wherever it would hold an entry
-- (James, 2026-12-11: "still missing the D-pad left hotkey button at the bottom. It still doesn't show as a viable
-- hotkey down there"): a button of the strip on D-pad Left, as the game's own zone story screen has one. The press
-- has two doors, the strip's button and the pad's step left (Page.Side: the pad hears the left stick's push too),
-- and whichever the console hands it by, or both, the list opens once (Actions.Menu).
local function MenuShown()
  local row = now ~= nil and now.place.menu ~= nil and Seen() or nil   -- the row drawn (Kept, above)
  return row ~= nil and Actions.Offers(now.place.menu, now.entry, row)
end

local function OpenMenu()
  local menu, entry = now and now.place.menu, now and now.entry
  return menu ~= nil and Actions.Press(Actions.MENU, function(row) return row ~= nil and Actions.Offers(menu, entry, row) end,
    function(row) return Actions.Menu(menu, entry, row) end)
end

local SPECS = {
  { button = "primary", name = PrimaryName, shown = PrimaryShown, run = Primary },
  { button = "d-pad left", name = Actions.MENU, shown = MenuShown, run = function() OpenMenu() end },
  { button = "right stick", name = "Reset Search",
    shown = function() return filters:Searches() or filters:Resets() or Resorts() end, run = function() Reset() end },
  { button = "left trigger", silent = true, run = function() tbl:Section(-1) end },
  { button = "right trigger", silent = true, run = function() if tbl:Section(1) then Near() end end },
}
-- The same with the left stick's click, for a view that names a stick: only there is L3 taken.
local STICK_SPECS = { { button = "left stick", name = function() return StickLabel() or "" end,
  shown = function() return StickLabel() ~= nil end, run = function() filters:Tick(now.view.stick) end } }
for i = 1, #SPECS do
  STICK_SPECS[i + 1] = SPECS[i]
end

local function Beside(row)
  local view = now.view
  if row == nil or not view.beside then
    Tooltips.Clear()
    return
  end
  -- beside gives the item's link and the count its row stands for (a number, or nil), or nil, a title and words
  local ran, link, second, text = Guard.Call("the tooltip of the view " .. view.name, view.beside, row, now.entry)
  besideRow, besideLink = nil, nil
  if ran and link then
    if view.words then
      besideRow, besideLink = row, link
    end
    Tooltips.Beside(link, type(second) == "number" and second or nil)
  elseif ran and second then
    Tooltips.Words(second, text)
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

-- Beside a filter: its label and the sentence its view declared for it (about), so a player can read what the
-- filter does before he sets it; nothing where it has none.
local FILTER = {}           -- what stands for "a filter" where the rest's two values name a row and a header: the
                            -- second is then the filter's declaration
local function FilterAbout(filter)
  local about = filter.about
  besideRow, besideLink = nil, nil
  if type(about) == "function" then
    local ran, text = Guard.Call("the sentence of the filter " .. filter.id, about)
    about = ran and text or nil
  end
  if about then
    Tooltips.Words(filter.label or filter.title, about)
  else
    Tooltips.Clear()
  end
end

-- What a row and a header name, laid beside: a filter's sentence, a header's sentence, a row's tooltip, or none.
local function Laying(row, header)
  if row == FILTER then
    FilterAbout(header)
  elseif header then
    About(header)
  else
    Beside(row)
  end
end

-- The tooltip beside, laid once the cursor rests (Tooltips.Rest).
local function Lay(row, header)
  if not now then
    return
  end
  laid, laidRow, laidHeader = true, row, header
  Laying(row, header)
  if row ~= FILTER and header == nil then Actions.Rested(row) end   -- (a button at odds with the row: one line)
end

local Moved, StopRest = Tooltips.Rest("the table's cursor", Lay)

-- The cursor is on the filter row: a row's or a header's tooltip goes at once (it is of a thing the cursor has
-- left), and the filter's sentence is laid once the cursor rests on it; from one filter to the next the sentence
-- stands until the next is laid, as a row's does.
local function OnFilters()
  local filter = filters:Under()
  local stays = laid and laidRow == FILTER and filter ~= nil and filter.about ~= nil
  if not stays then
    StopRest()
    laid = false
    Beside(nil)
  end
  if filter and filter.about then
    Moved(FILTER, filter)
  end
end

-- The buttons follow the cursor at once; the tooltip beside follows it once it rests, and a cursor on nothing
-- clears it at once. A page read again under a still cursor leaves the tooltip as it is; where the words of the
-- cursor's own row changed (`changed`) it is laid once more after the rest, and keeps its scroll where its item is
-- the same (Tooltips.Beside).
local function OnCursor(row, header, changed)
  if now then
    Actions.Refresh()
    refresh()
    if band == "filters" then
      OnFilters()
    elseif row == nil and header == nil then
      StopRest()
      laid = false
      Beside(nil)
    else
      if laid and laidRow == FILTER then
        StopRest()              -- a filter's sentence goes at once as the cursor returns to the table
        laid = false
        Tooltips.Clear()
      elseif changed then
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
  Log.Add("ui U15", "the filters at %s %s: %s", now.place.name, how, filters:Said())
end

-- A filter's value kept as his choice at the place on show: the words for the session, any other in Choices; and `off`, a tick
-- alone this one turned off (Filters: alone).
local function KeepOne(id, value, off)
  if id == now.words then
    typed[now.place.name] = value
  else
    Choices.Set(now.place.name, "filter " .. id, value)
  end
  if off then
    Choices.Set(now.place.name, "filter " .. off, false)
  end
end

local function OnFilter(id, value, off)
  Said("changed (" .. id .. ")")
  KeepOne(id, value, off)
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
      Log.Add("ui U15", "a filter's list opened while the strip's buttons are set aside by another (%s layers)", Input.Layers())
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

-- The right stick's click, Reset Search (James: "When I click R3 to clear the filters, it should focus the search
-- box"; of the Market, 2026-12-11: "reset the first thing back to just deals being checked. I don't think it should
-- mess with the categories"): every filter back to the view's default but those it declares to stay (Views: stays),
-- the words emptied, their kept choices taken back, and one reading asked as for any filter's change (none where
-- nothing changed); then, from a row, a header or a filter alike, the cursor on the search box, where the page has
-- one, the keyboard shut (James, 2026-12-11 16:49: "instead of actually focusing the search box, it should just set
-- the hover position there. The problem is that when it focuses it, it actually opens a keyboard, but a lot of
-- times I'm just trying to clear everything"): a press there opens it. The table shows its top. One line: what
-- it reset and what it left, by id, where the cursor went from, and the filters as they now stand. On a page with a
-- search box the click is on the strip whatever is set, so with nothing to reset it still takes the cursor there
-- (James, after 0.1.68: "Without additional filters, if I click R3, it needs to still focus the search box"); on
-- one with none, only while it would change something. Where the view declares the order a reset puts it in
-- (Views: reset), the sort goes to it and is kept as any sort he chose (James, 2026-12-11 19:14: "When I click R3
-- to reset the filters, it should also set the sort to seen, like most recent seen at the top": the Market's).
function Resorts()
  local to = now and now.view.reset
  return to ~= nil and (now.sort ~= to.column or now.order ~= to.order)
end

function Reset()
  local from = band == "filters" and "a filter" or tbl:Header() and "a header" or "a row"
  local list, reset, left = now.view.filters or {}, {}, {}
  for i = 1, #list do
    local ids = list[i].stays and left or list[i].kind ~= "open" and reset or {}   -- (an opener holds no value)
    ids[#ids + 1] = list[i].id
  end
  local changed = filters:Reset()
  if changed then
    typed[now.place.name] = nil
    for i = 1, #reset do
      Choices.Set(now.place.name, "filter " .. reset[i], nil)
    end
  end
  local sorted = Resorts()
  if sorted then
    now.sort, now.order = now.view.reset.column, now.view.reset.order
    Choices.Set(now.place.name, "sort", now.sort)
    Choices.Set(now.place.name, "order", now.order)
    tbl:Sorted(now.sort, now.order)
  end
  local searching = filters:Search(false)
  if searching then SetBand("filters") end
  Said((changed and "reset (" .. table.concat(reset, ", ") .. ")" or "had nothing to reset")
    .. (left[1] and ", left (" .. table.concat(left, ", ") .. ")" or "")
    .. (sorted and ", the sort back to " .. now.sort .. " " .. now.order or "") .. ", the cursor from " .. from
    .. (searching and " to the search box" or ", which stays: the page has no search box"))
  if changed or sorted then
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
  if now and to == "filters" then
    OnFilters()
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

-- What the place on show was asked with, in one text: its sort, every filter's choice, the words typed.
local function Asked()
  return tostring(now.sort) .. " " .. tostring(now.order) .. "; " .. filters:Said() .. "; "
    .. tostring(now.words and filters:Values()[now.words] or "")
end

-- The place on show left (Kept, above): for another place, a place that keeps has its list kept, landed, with its
-- ask; any other leaving lets the list kept go. A place that does not keep leaves the list kept as it is.
local function Kept(passing)
  if not passing then
    kept.place = nil
    tbl:Keep(false)
  elseif now and now.place.keep then
    local keeps = tbl:Keep(true)
    kept.place, kept.given, kept.asked = keeps and now.place.name or nil, now.entry.given, keeps and Asked() or nil
    kept.ms = Clock.Ms()
  end
end

local function Leave()
  filters:Close()
  if now and now.cancel then
    Guard.Call("a reading's cancel", now.cancel)
  end
  besideRow, besideLink, laid, laidRow, laidHeader = nil, nil, false, nil, nil
  Kept(passing)
  if now then Left.Gone(now.view) end
  now, refresh, unsure = nil, nil, false
  tbl:Stop()
  unfollow()
  StopRest()
  if not passing then Tooltips.Clear() end
  passing = false
end

-- The place on show is left for another (a tab, a place opened, Back): the card beside it stays where it is until
-- the next place lays its own over it once its cursor rests, as a cursor's step within a place does (the game's
-- LayoutItem clears the lines and keeps the card's fragment, zo_tooltip_gamepad.lua:30-38; its ClearTooltip
-- says to keep the fragment where one is laid again at once, :153-155), or clears it where its cursor has none.
-- So the right of the screen does not fade out and in at each change of tab. Any other leaving clears it.
-- The view's status lines, asked again and drawn; the band hidden where the view has none.
local function Status()
  local view = now.view
  status.band:SetHidden(view.status == nil)
  if view.status then
    local ran, one, two = Guard.Call("the status of a view", view.status, now.entry)
    status.one:SetText(ran and one or "")
    status.two:SetText(ran and two or "")
  end
end

function Page.Passing() passing = true end

function Page.Start(screen)
  tbl = Table.New({ screen = screen, rows = ROWS })
  filters = Filters.New({ screen = screen })
  local band = Controls.Named(screen):GetNamedChild("Status")
  status = { band = band, one = band:GetNamedChild("Line1"), two = band:GetNamedChild("Line2") }
  tbl:Heard(OnCursor)
  follow, unfollow = Events.Timer("the page's ask after the reading under way", function()
    if now and now.again then
      Ask("kept")
    end
  end)
  filters:Heard(OnFilter)
  filters:Listed(OnList)
  Tooltips.Lines("the words of the row beside", RowWords)
end

-- The list kept put back, where it is the place's own as he asked it (Kept, above); else let go at a place that
-- keeps. True where it is on show.
local function Return(place, entry)
  if not place.keep then
    return false
  end
  local back = kept.place == place.name and kept.given == entry.given and kept.asked == Asked()
  local n = back and tbl:Return()
  kept.place = nil
  if not n then
    tbl:Keep(false)
    return false
  end
  unsure = true
  Log.Add("ui U20", "the place %s shows its kept list at once: %.0f rows, kept %.0f ms before", place.name, n,
    Clock.Ms() - kept.ms)
  return true
end

function Page.Enter(place, entry, take, pressed)
  passing = false               -- the place before is left: its card stays for this one, whatever its leaving held
  local view = Views.Get(place.view)
  if not view then
    error("the place \"" .. tostring(place.name) .. "\" shows a view nobody declared", 2)
  end
  Left.Back(view)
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
  Status()
  SetBand("table")
  local off
  off, refresh = Input.Buttons("page", view.stick and STICK_SPECS or SPECS)
  take(off)
  -- The reading is asked for first: it empties the table of the rows of the place before, so the actions are
  -- never asked about a row of another view. Where the place kept its list for this return, that list is on show
  -- at once and read again behind it (Kept, above).
  Ask(Return(place, entry) and "kept" or "row")
  take(Actions.Show(place.actions, entry, Page.Row, Seen))
end

function Page.Row()
  return not unsure and Seen() or nil
end

function Page.Under()
  return now and tbl:Under() or nil
end

-- The place asked again as it stands, while its reading is under way: that reading is let end and land, and this
-- ask follows it (Landed), so asks that come faster than a reading ends never throw away the list being gathered
-- and a list lands at the end of every reading. A new list at its top ("top") reads at once, as every ask of his.
-- An ask is held only behind a reading that is still alive (tbl:Reading): one that ended without landing (its
-- step threw) holds nothing, and the place reads again at this ask, with one line for the export.
function Page.Again(cursor)
  if not now then
    return
  end
  Status()
  local alive, died = tbl:Reading()
  if cursor ~= "top" and alive then
    now.again = true
    return
  elseif died then
    Log.Add("ui U18", "the place %s is asked again after its reading ended without its rows (a throw was caught while it "
      .. "ran): it reads again%s", now.place.name, now.again and ", the ask held behind it included" or "")
  end
  Ask(cursor == "top" and "top" or "kept")
end

function Page.Relay()
  if not (now and laid) then
    Tooltips.Clear()
  else
    Laying(laidRow, laidHeader)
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

function Page.Set(values, box)
  if not now then return end
  for id, value in pairs(values) do
    KeepOne(id, value, filters:Set(id, value))
  end
  local boxed = box and filters:Search(false)
  if boxed then SetBand("filters") end
  Said(boxed and "set, the cursor to the search box" or "set")
  Ask("top")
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
      tbl:Headers()             -- the stop under the filter row, however the cursor came to the row
      SetBand("table")
      return true
    end
    return false
  end
  if tbl:Step(n) then
    if n > 0 then Near() end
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
    local moved = filters:Side(n)
    OnFilters()
    return moved
  end
  -- D-pad right on a row (not on the headers): to the search box, the keyboard open, as the old add-on did; down
  -- from the filter row is the headers, then the row, which the table kept.
  if n > 0 and tbl:Header() == nil and filters:Search(true) then
    SetBand("filters")
    return true
  end
  -- A step left on a row: the row's Actions list (on the headers it moves to the next column, as before).
  if n < 0 and OpenMenu() then
    return true                 -- (the panel's own line says it is up)
  end
  return tbl:Side(n)
end

GM.Page = Page
