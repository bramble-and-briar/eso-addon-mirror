-- MarketPanel: the Market's Filters panel, every filter the Market browses by in the side panel (ui/Panel.lua),
-- beside the list it filters (James, 2026-12-19: "Probably, it could be a filters button or something like that,
-- which pops open all the filters that you could possibly use to browse the market"; of the search editor beside
-- it, he chose one form). It is the trader's Browse tab's own rows (game/TradeSearch.Rows: Name, the category's own
-- filters, Quality, the prices) with the Category tree where the Browse tab has its Category, Type and Subtype
-- (market/Tree.lua), then the Market's own ticks and Seen. Each line its value at its right, dim at its first.
-- Every change is the Market's at once (Page.Set: kept as his choice, the list read again behind the panel); the
-- panel's text is the search in a line, as Save Search keeps it.
--
-- The form: A on a choice opens its choices in the same panel, the cursor on the one chosen (Back returns with
-- nothing changed); A on Name, a price or a level opens the keyboard on it; A on a tick turns it; A on Category
-- opens the tree. The pad's left and right step a choice where it stands. Triangle (Clear) puts the row back to
-- its first value. Square saves the filters as a search on the active Shopping List (market/Search.lua: one
-- category, or the whole store with the categories kept beside it), Save Changes where the panel was opened on a
-- saved search; greyed where the search would be the whole store, which the Shopping List refuses. Back closes it.
-- The tree: a line a header, a header opened its categories under it, a category opened its subcategories, each
-- indented under its parent, its value All, None, "3 of 7", or Shown and Hidden for one with none under it. A
-- shows or hides the line's node whole; Square shows it alone (Only This); Triangle and the pad's right open a
-- node, the pad's left closes it (or goes to its parent); Back returns to the form.
--
-- Its ways in, each an action (ui/Actions.lua):
--   "filters"       Triangle on the Market, as the filter row's Filters is (market/Words.lua's opener)
--   "searchLike"    an entry of a Market row's Actions list (D-pad Left): the Market's filters set to the search
--                   the trader's Browse tab sets from the row's listing (TradeSearch.FromItem), and the panel up
--   "applySearch"   a saved search's row (the Shopping List's tick on): its A (Nav's market `kinds`) sets the
--                   Market's filters to it (MarketSearch.Apply: the tick off, so the regular Market shows) and
--                   puts the cursor on the search box, its words there as if typed (James, 2026-12-21: "hover the
--                   search text box"); any item's Listings or Sales opens from there as from any row
--   "editSearch"    an entry of a saved search's Actions list: the filters set to it and the panel up, Square Save
--                   Changes
--   "removeSearch"  an entry of a saved search's Actions list: takes it off the Shopping List
-- Each of the actions on a saved search is shown where the Shopping List keeps searches (its API 3) and the
-- game's model of the Browse tab is there. One "ui U24" line a search saved, changed, set or taken off, or
-- refused by the Shopping List, with its words as the Market shows them.
local GM = GuildMarket
local Log = GM.Log
local Signal = GM.Signal
local Loop = GM.Loop
local Views = GM.Views
local Actions = GM.Actions
local Nav = GM.Nav
local Panel = GM.Panel
local Page = GM.Page
local Shell = GM.Shell
local Alert = GM.Alert
local ShoppingList = GM.ShoppingList
local TradeSearch = GM.TradeSearch
local Tree = GM.MarketTree
local Search = GM.MarketSearch

local MarketPanel = {}

local MARKET = "market"
local TICKS = { { id = "deals", label = "Deals" }, { id = "fast", label = "Fast Sellers" },
  { id = "scalp", label = "Scalp Candidates" } }
local INDENT = "    "
local KEPT_OFF = { header = true, category = true, subcategory = true }   -- the Browse tab's rows the tree stands for

local P = nil                  -- the panel up: { values, search, id, rows, lines, values, dim, choosing, tree, open }
local Form, Relist, Step, Fold -- (below)

local function Line(search)
  local words, rest = TradeSearch.Describe(search)
  if words and rest ~= "" then
    return words .. TradeSearch.DASH .. rest
  end
  return words or rest
end

-- The Market's filters as they stand (the place's kept choices: each change is kept as it is made).
local function Values()
  local values = Page.Kept(Nav.Place(MARKET), {})
  for _, filter in ipairs(Views.Get(MARKET).filters) do
    if values[filter.id] == nil then
      values[filter.id] = filter.default ~= nil and filter.default or (filter.kind == "tick" and false or "")
    end
  end
  values.seen = values.seen ~= "" and values.seen or "any"
  return values
end

-- Changes the Market's filters: those named, at once, and the panel's search read from them again.
local function Set(changes)
  for id, value in pairs(changes) do
    P.values[id] = value
  end
  P.search = TradeSearch.Copy(Search.Of(P.values))
  Page.Set(changes)
end

-- The search's own rows changed (TradeSearch's Choose, Type, Clear, Step): its words and what the panel keeps.
local function Changed()
  Set({ words = P.search.NameSearch or "", search = TradeSearch.Pack(P.search) })
end

-- ---------------------------------------------------------------- the form

local SEEN = nil                -- the Seen filter's declaration, once

local function SeenFilter()
  if not SEEN then
    for _, filter in ipairs(Views.Get(MARKET).filters) do
      SEEN = filter.id == "seen" and filter or SEEN
    end
  end
  return SEEN
end

local function SeenAt()
  local options = SeenFilter().options
  for i = 1, #options do
    if options[i].id == P.values.seen then
      return i, options
    end
  end
  return 1, options
end

local function Add(id, label, kind, value, default)
  local n = #P.rows + 1
  local row = P.kept[n] or {}
  P.kept[n] = row
  row.id, row.label, row.kind, row.value, row.default = id, label, kind, value, default
  P.rows[n] = row
end

local function Rows()
  for i = #P.rows, 1, -1 do
    P.rows[i] = nil
  end
  local trader = {}
  TradeSearch.Rows(P.search, trader)
  for i = 1, #trader do
    local row = trader[i]
    if not KEPT_OFF[row.id] then
      Add(row.id, row.label, row.kind, row.value, row.default)
    end
    if row.id == "words" then
      Add("category", "Category", "tree", Tree.Words(P.values.category), (P.values.category or "") == "")
    end
  end
  for i = 1, #TICKS do
    local on = P.values[TICKS[i].id] == true
    Add(TICKS[i].id, TICKS[i].label, "tick", on and "On" or "Off", on == (TICKS[i].id == "deals"))
  end
  local at, options = SeenAt()
  Add("seen", "Seen", "seen", options[at].label, at == 1)
end

local function Said()
  local line = Line(P.search)
  if Tree.Search(P.values.category) == false then
    line = line .. "\n" .. "Categories: " .. Tree.Words(P.values.category) .. " (a trader searches every category)"
  end
  return line
end

function Form(id)
  Rows()
  P.lines, P.shown, P.dim = {}, {}, {}
  local at = 1
  for i = 1, #P.rows do
    P.lines[i], P.shown[i], P.dim[i] = P.rows[i].label, P.rows[i].value, P.rows[i].default
    at = P.rows[i].id == id and i or at
  end
  P.choosing, P.tree = nil, false
  return { title = P.title, text = Said(), lines = P.lines, values = P.shown, dim = P.dim, at = at,
    left = function() return Step(-1) end, right = function() return Step(1) end }
end

function Relist(id)
  Panel.Relist(Form(id))
end

local function Row()
  if not P or P.choosing or P.tree then
    return nil
  end
  return P.rows[Panel.Picked() or 0]
end

-- ---------------------------------------------------------------- the tree

local function Shows(nodes, i)
  local parent = nodes[i].parent
  while parent do
    if not P.open[parent] then
      return false
    end
    parent = nodes[parent].parent
  end
  return true
end

local function NodeWords(i)
  local on, all = Tree.Count(P.values.category, i)
  if Tree.Nodes()[i].leaf then
    return on > 0 and "Shown" or "Hidden"
  end
  return on == all and "All" or on == 0 and "None" or (GM.Text.Count(on) .. " of " .. GM.Text.Count(all))
end

local function TreeList(node)
  local nodes = Tree.Nodes()
  P.lines, P.shown, P.dim, P.at = {}, {}, {}, {}
  local at = 1
  for i = 1, #nodes do
    if Shows(nodes, i) then
      local n = #P.lines + 1
      P.lines[n] = string.rep(INDENT, nodes[i].depth - 1) .. nodes[i].label
      P.shown[n] = NodeWords(i)
      P.dim[n], P.at[n] = P.shown[n] == "All" or P.shown[n] == "Shown", i
      at = i == node and n or at
    end
  end
  P.tree = true
  local on, all = Tree.Count(P.values.category)
  Panel.Relist({ title = "Category", text = Tree.Words(P.values.category) .. " (" .. GM.Text.Count(on) .. " of "
    .. GM.Text.Count(all) .. ")", lines = P.lines, values = P.shown, dim = P.dim, at = at,
    left = function() return Fold(false) end, right = function() return Fold(true) end })
end

local function Node()
  return P and P.tree and P.at[Panel.Picked() or 0] or nil
end

local function SetTree(value, node)
  Set({ category = value })
  TreeList(node)
end

-- Opens (true) or closes the node under the cursor; closing a node with nothing open under it goes to its parent.
function Fold(open)
  local node = Node()
  if not node then
    return false
  end
  local nodes = Tree.Nodes()
  if open and not nodes[node].leaf and not P.open[node] then
    P.open[node] = true
  elseif not open and P.open[node] then
    P.open[node] = nil
  elseif not open and nodes[node].parent then
    node = nodes[node].parent
    P.open[node] = nil
  else
    return false
  end
  TreeList(node)
  return true
end

-- ---------------------------------------------------------------- the buttons

-- A choice row's step left or right where it stands: a trader row's by TradeSearch, Seen's along its options.
function Step(by)
  local row = Row()
  if not row then
    return false
  elseif row.kind == "seen" then
    local at, options = SeenAt()
    Set({ seen = options[(at - 1 + by) % #options + 1].id })
  elseif row.kind == "tick" then
    Set({ [row.id] = not P.values[row.id] })
  elseif row.kind ~= "choice" or not TradeSearch.Step(P.search, row.id, by) then
    return false
  else
    Changed()
  end
  Relist(row.id)
  return true
end

local function Choices(row)
  local choices, at = {}, 1
  if row.kind == "seen" then
    local options
    at, options = SeenAt()
    for i = 1, #options do
      choices[i] = options[i].label
    end
  else
    at = select(2, TradeSearch.Choices(P.search, row.id, choices))
  end
  P.choosing = row
  Panel.Relist({ title = row.label, text = "", lines = choices, at = at })
end

local function Chosen()
  local row = P.choosing
  if row.kind == "seen" then
    Set({ seen = SeenFilter().options[Panel.Picked() or 1].id })
  else
    TradeSearch.Choose(P.search, row.id, Panel.Picked() or 1)
    Changed()
  end
  Relist(row.id)
end

local function Select()
  if P.tree then
    local node = Node()
    return node and SetTree(Tree.Toggle(P.values.category, node), node)
  elseif P.choosing then
    return Chosen()
  end
  local row = Row()
  if not row then
    return
  elseif row.kind == "tree" then
    return TreeList(nil)
  elseif row.kind == "tick" then
    return Step(1)
  elseif row.kind == "choice" or row.kind == "seen" then
    return Choices(row)
  end
  local id = row.id
  Panel.Type(Panel.Picked(), TradeSearch.Typed(P.search, id), function(text)
    if P then
      TradeSearch.Type(P.search, id, text)
      Changed()
      Relist(id)
    end
  end)
end

local function Save()
  if P.tree then
    local node = Node()
    return node and SetTree(Tree.Only(P.values.category, node), node)
  end
  local search, why = Search.Saved(P.values)
  if not search then
    return Alert.Tell("ui U24", "Not saved: " .. why)
  end
  local added, reason, savedId
  if P.id then
    added, reason, savedId = ShoppingList.ReplaceSearch(P.id, search)
  else
    added, reason, savedId = ShoppingList.AddSearch(search)
  end
  Log.Add("ui U24", "a search %s (%s): %s, its id %s", P.id and "changed" or "saved", tostring(reason), Line(search),
    tostring(savedId))
  if added or reason == "already" then
    P.id = savedId or P.id
    Panel.Close("saved")
  else
    Alert.Tell("ui U24", "The Shopping List did not take the search: " .. tostring(reason))
  end
end

local function Clear()
  if P.tree then
    local node = Node()
    return Fold(not (node and P.open[node]))
  end
  local row = Row()
  if not row then
    return
  elseif row.kind == "tree" then
    Set({ category = "" })
  elseif row.kind == "tick" then
    Set({ [row.id] = row.id == "deals" })
  elseif row.kind == "seen" then
    Set({ seen = "any" })
  else
    TradeSearch.Clear(P.search, row.id)
    Changed()
  end
  Relist(row.id)
end

local function Back()
  if P.tree or P.choosing then
    Relist(P.choosing and P.choosing.id or "category")
  else
    Panel.Close("done")
  end
end

local function Cleared()
  if P.tree then
    local node = Node()
    return node == nil or Tree.Nodes()[node].leaf
  end
  local row = Row()
  return row == nil or row.default
end

local BUTTONS = {
  { button = "primary", name = function()
      local node = Node()
      if node then
        local words = NodeWords(node)
        return (words == "All" or words == "Shown") and "Hide" or "Show"
      end
      return "Select"
    end, run = Select },
  { button = "secondary", name = function()
      return P and P.tree and "Only This" or P and P.id and "Save Changes" or "Save Search"
    end,
    shown = function() return P ~= nil and not P.choosing end,
    enabled = function() return P ~= nil and (P.tree or Search.Saved(P.values) ~= nil) end, run = Save },
  { button = "tertiary", name = function()
      local node = Node()
      return node and (P.open[node] and "Close" or "Open") or "Clear"
    end, run = Clear, shown = function() return P ~= nil and not P.choosing and not Cleared() end },
  { button = "back", name = function() return P and (P.choosing or P.tree) and "Back" or "Done" end, run = Back },
}

-- Opens the panel on the Market's filters as they stand: id the saved search Square changes, nil for a new one.
-- False where the panel cannot be shown, or the Market is not on show.
function MarketPanel.Open(id)
  local place = Shell.Place()
  if P or Panel.Up() or not place or place.name ~= MARKET or not TradeSearch.Present() then
    return false
  end
  P = { values = Values(), id = id, title = id and "Saved Search" or "Filters", rows = {}, kept = {}, open = {} }
  P.search = TradeSearch.Copy(Search.Of(P.values))
  local options = Form(nil)
  options.side, options.pick, options.buttons = true, true, BUTTONS
  options.closed = function()
    P = nil
  end
  if not Panel.Open(options) then
    P = nil
    return false
  end
  return true
end

-- ---------------------------------------------------------------- the actions

local function Get(row, place, name)
  local view = place and Views.Get(place.view)
  return view and view.get and view.get(row, name) or nil
end

local function SavedId(row, place)
  return Get(row, place, "what") == "search" and Get(row, place, "search") or nil
end

-- Sets the Market's filters to a search (a saved one's, or one made from an item), for the place on show; with
-- `box`, the cursor to the search box (Page.Set).
local function Apply(search, how, box)
  Log.Add("ui U24", "a search %s on the Market: %s", how, Line(search))
  Page.Set(Search.Apply(search), box)
end

Actions.Declare({ id = "filters", label = "Filters", button = "tertiary", rowless = true,
  shows = function() return TradeSearch.Present() end,
  run = function() MarketPanel.Open(nil) end })

-- (declared whatever is loaded: Nav's market `kinds` names it; only a saved search's row, which needs both, runs it)
Actions.Declare({
  id = "applySearch", label = "Show Items",
  run = function(row, place)
    local saved = ShoppingList.Search(SavedId(row, place))
    if saved then
      Apply(saved.search, "set", true)
    end
  end,
})

if ShoppingList.Searching() and TradeSearch.Present() then
  Actions.Declare({
    id = "searchLike", menu = true, label = "Search Like This",
    shows = function(row, place) return Get(row, place, "link") ~= nil and Get(row, place, "what") == "item" end,
    run = function(row, place)
      Apply(TradeSearch.FromItem(Get(row, place, "link")), "made from an item")
      MarketPanel.Open(nil)
    end,
  })
  Actions.Declare({
    id = "editSearch", menu = true, label = "Edit Search",
    shows = function(row, place) return SavedId(row, place) ~= nil end,
    run = function(row, place)
      local saved = ShoppingList.Search(SavedId(row, place))
      if saved then
        Apply(saved.search, "set to change")
        MarketPanel.Open(saved.searchId)
      end
    end,
  })
  Actions.Declare({
    id = "removeSearch", menu = true, label = "Remove Search",
    shows = function(row, place) return SavedId(row, place) ~= nil end,
    run = function(row, place)
      local id = SavedId(row, place)
      local saved = ShoppingList.Search(id)
      local gone = ShoppingList.RemoveSearch(id)
      Log.Add("ui U24", "a search taken off (%s): %s, its id %s", gone and "gone" or "not on the list",
        saved and Line(saved.search) or "?", tostring(id))
    end,
  })

  Signal.On(Loop.LOADED, function()
    local place = Nav.Place(MARKET)
    place.menu = place.menu or {}
    place.menu[#place.menu + 1] = "searchLike"
    place.menu[#place.menu + 1] = "editSearch"
    place.menu[#place.menu + 1] = "removeSearch"
  end)
end

GM.MarketPanel = MarketPanel
