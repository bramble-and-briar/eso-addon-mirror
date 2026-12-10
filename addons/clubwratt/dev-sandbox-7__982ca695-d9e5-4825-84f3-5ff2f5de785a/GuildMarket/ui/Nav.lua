-- Nav: navigation as one table of data. Which view a place shows, which actions show there, what a press on a
-- row opens, how the place it opens is filtered and where its cursor lands, which places are tabs: each is a
-- line of PLACES below and nothing else. A change of navigation is an edit to this table; no screen's code
-- reads a place's name.
--
--   market = {
--     view    = "market",                        -- a view some feature declared (Views.Declare)
--     tab     = "Market",                        -- its word on the tab strip: the place is one of TABS
--     actions = { "buy", "addToBuyList", "card" },   -- ids of actions (Actions.Declare), as buttons for the row
--     press   = {                                -- the primary button on a row
--       open   = "itemListings",                 -- the place it opens; Back returns to this one
--       label  = "Listings",                     -- the button's word
--       filter = { item = "row" },               -- what the opened place is given, by name (below)
--       cursor = "cheapest",                     -- where its cursor lands (below)
--     },
--   },
--
-- A place with a `tab` is where an ordinary opening goes: the shell opens on the tab he left, on its first row
-- (ui/Shell.lua says where the cursor stands as a place comes). A place with no tab is a detour or an inner page (an item's listings): it is opened by a press or by
-- Shell.Open(name, given), Back returns to where he was, and where he was is kept.
-- Places that share an `overlay` (a name: "item" for the pages about one item) are one overlay over the place
-- they were opened from: opening one of them from another, of the same item or of another, takes its place
-- rather than opening over it, so one Back from any of them returns to the place under the overlay.
-- Each place keeps its own choices (sort, ticks), by the place's name.
--
-- A filter's value is "row" (the row pressed), "row.<name>" (what the pressed view's get(row, name) returns,
-- or row[name] where the row is a table), "given.<name>" (what this place was itself given), or any other
-- value as it stands. The opened view's reading finds them in ask.given.
-- cursor is "row" (land on the row equal to the one pressed, when it comes), or a word the opened view's
-- reading understands: it finds the word in ask.cursor and answers with rows:Land(row).
--
-- An action that sits in no place by decision (one run by its id alone, one whose button was taken off) is a
-- line of APART with the reason, so that an action left out of every place by mistake is found as the add-on loads.
--
--   Nav.Load({ tabs = TABS, places = PLACES, apart = APART })   sets the table (this file's own as it loads; a
--                          test's, which may leave `apart` out and is then not held to use everything declared)
--   Nav.Place(name)        the place, with place.name; nil for none
--   Nav.Tabs()             the tab places' names, in order
--   Nav.Filter(press, row, view, given)   the table a press hands the place it opens
--   Nav.Check()            throws, naming every fault at once, where a place names a view or an action nobody
--                          declared, a press opens no place, a tab is no place or is in an overlay, an
--                          overlay is no name, two actions of a place sit on
--                          one button, an action sits on the primary button of a place that has a press, or
--                          a place names an action that has no button. Under a table that names what is set
--                          apart it also faults a declared view no place shows, a declared action that sits
--                          in no place and is not set apart, and one set apart that is not declared or sits
--                          in a place. It runs once as the add-on loads, guarded: a fault is one line under
--                          "error"
local GM = GuildMarket
local Guard = GM.Guard
local Signal = GM.Signal
local Loop = GM.Loop
local Views = GM.Views
local Actions = GM.Actions

local Nav = {}

-- The add-on's places: the map of the features' specification, section 0, with each feature's names as built.
local TABS = { "market", "scans", "trades" }
local PLACES = {
  market = { view = "market", tab = "Market", actions = { "buy", "viewListings" },
    press = { open = "itemSales", label = "View Sales", filter = { item = "row.item" } } },
  scans = { view = "scans", tab = "Scans", actions = { "yourGuilds" },
    press = { open = "traderListings", label = "View Listings", filter = { trader = "row.trader" } } },
  trades = { view = "trades", tab = "Trades", actions = { "viewListings" },
    press = { open = "itemSales", label = "View Sales", filter = { item = "row.item", period = "row.period" } } },
  guilds = { view = "guilds", title = "Your Guilds", actions = { "traderScans" } },
  traderListings = { view = "traderListings", title = "Listings", actions = { "buy", "viewListings" },
    press = { open = "itemSales", label = "View Sales", filter = { item = "row.item" } } },
  itemListings = { view = "itemListings", title = "Listings", overlay = "item", actions = { "buy" },
    press = { open = "itemSales", label = "View Sales", filter = { item = "given.item" } } },
  itemSales = { view = "itemSales", title = "Sales", overlay = "item",
    press = { open = "itemListings", label = "View Listings", filter = { item = "given.item" } } },
}
local APART = {
  buyList = "the Buy List's add and remove: the action \"buy\" hands its button on to it by its id",
  card = "the item card: run by its id where no screen can open (the lookup, the trader's own screens)",
  searchTrader = "the hand-off to the trader's own listing: its button is taken off every place",
}

local places, tabs, apart = {}, {}, nil

function Nav.Load(nav)
  places, tabs, apart = nav.places or {}, nav.tabs or {}, nav.apart
  for name, place in pairs(places) do
    place.name = name
  end
end

function Nav.Place(name)
  return places[name]
end

function Nav.Tabs()
  return tabs
end

local function Value(source, row, view, given)
  if type(source) ~= "string" then
    return source
  end
  if source == "row" then
    return row
  end
  local name = string.match(source, "^row%.(.+)$")
  if name then
    if view and view.get then
      return view.get(row, name)
    end
    return type(row) == "table" and row[name] or nil
  end
  name = string.match(source, "^given%.(.+)$")
  if name then
    return given and given[name]
  end
  return source
end

function Nav.Filter(press, row, view, given)
  local out = {}
  for name, source in pairs(press.filter or {}) do
    out[name] = Value(source, row, view, given)
  end
  return out
end

-- The faults of one place, added to `faults`.
local function CheckPlace(name, place, faults)
  local function Say(text)
    faults[#faults + 1] = "the place \"" .. name .. "\" " .. text
  end
  if not Views.Get(place.view) then
    Say("shows the view \"" .. tostring(place.view) .. "\", which nobody declared")
  end
  if place.overlay ~= nil and (type(place.overlay) ~= "string" or place.tab) then
    Say("has an overlay that is no name, or is a tab in an overlay")
  end
  local press = place.press
  if press and not places[press.open] then
    Say("opens the place \"" .. tostring(press.open) .. "\" on a press, which is no place")
  end
  local taken = {}
  for i = 1, #(place.actions or {}) do
    local id = place.actions[i]
    local action = Actions.Get(id)
    local fault = Actions.Fault(id)
    if fault then
      Say(fault)
    elseif taken[action.button] then
      Say("has two actions on the button " .. action.button .. ": \"" .. taken[action.button] .. "\" and \"" .. id .. "\"")
    elseif action.button == "primary" and press then
      Say("has the action \"" .. id .. "\" on the primary button, which its press holds")
    else
      taken[action.button] = id
    end
  end
end

-- The faults of what is declared and used nowhere, under a table that names what is set apart.
local function CheckUsed(faults)
  local shown, sits = {}, {}
  for _, place in pairs(places) do
    shown[place.view or ""] = true
    for i = 1, #(place.actions or {}) do
      sits[place.actions[i]] = true
    end
  end
  local views, ids = Views.Names(), Actions.Ids()
  for i = 1, #views do
    if not shown[views[i]] then
      faults[#faults + 1] = "the view \"" .. views[i] .. "\" is shown by no place"
    end
  end
  for i = 1, #ids do
    if not sits[ids[i]] and not apart[ids[i]] then
      faults[#faults + 1] = "the action \"" .. ids[i] .. "\" sits in no place and is not set apart"
    end
  end
  for id in pairs(apart) do
    if not Actions.Get(id) or sits[id] then
      faults[#faults + 1] = "the action \"" .. id .. "\" is set apart, and " ..
        (sits[id] and "sits in a place" or "nobody declared it")
    end
  end
end

function Nav.Check()
  local faults, names = {}, {}
  for name in pairs(places) do
    names[#names + 1] = name
  end
  table.sort(names)
  for i = 1, #names do
    CheckPlace(names[i], places[names[i]], faults)
  end
  for i = 1, #tabs do
    if not places[tabs[i]] then
      faults[#faults + 1] = "the tab \"" .. tostring(tabs[i]) .. "\" is no place"
    elseif not places[tabs[i]].tab then
      faults[#faults + 1] = "the tab \"" .. tabs[i] .. "\" has no word for the tab strip"
    end
  end
  if apart then
    CheckUsed(faults)
  end
  if faults[1] then
    table.sort(faults)
    error("Nav.Check: " .. table.concat(faults, "; "), 2)
  end
end

Nav.Load({ tabs = TABS, places = PLACES, apart = APART })

-- Every file has run by the add-on's load event, so every view and action is declared by then.
Signal.On(Loop.LOADED, function()
  Guard.Call("the places of Nav", Nav.Check)
end)

GM.Nav = Nav
