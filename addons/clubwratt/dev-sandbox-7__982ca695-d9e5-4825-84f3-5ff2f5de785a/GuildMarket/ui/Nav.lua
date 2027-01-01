-- Nav: navigation as one table of data. Which view a place shows, which actions show there, what a press on a
-- row opens, how the place it opens is filtered and where its cursor lands, which places are tabs, which are the
-- pages of one overlay and in what order: each is a line of the tables below and nothing else. A change of
-- navigation is an edit to these tables; no screen's code reads a place's name.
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
--     keep    = true,                            -- its last list is kept as it is left for another place, and
--                                                -- shown at once at its return (ui/Page.lua: Kept)
--     kinds   = {                                -- another press and hold for a row of another kind: by what
--       search = { press = { ... }, hold = { ... } },   -- get(row, "what") answers, in place of the place's own
--     },                                         -- (a press may `run` an action by its id, with its `label`, in
--                                                -- place of `open`: it opens no place)
--     hold    = {                                -- what the action `viewListings` (Square held) opens from a row
--       open   = "itemListings",                 -- the place it opens
--       needs  = "item",                         -- it shows where the row answers this name (the view's get)
--       filter = { item = "row.item" },          -- what the opened place is given, as a press's
--     },                                         -- (a place that names none: the item's Listings of the row's item)
--   },
--
-- A place with a `tab` is where an ordinary opening goes: the shell opens on the tab he left, on its first row
-- (ui/Shell.lua says where the cursor stands as a place comes). A place with no tab is a detour or an inner page (an item's listings): it is opened by a press or by
-- Shell.Open(name, given), Back returns to where he was, and where he was is kept.
-- Places that share an `overlay` (a name: "item" for the pages about one item, "guild" for those about one guild)
-- are one overlay over the place they were opened from: opening one of them from another, of the same subject or
-- of another, takes its place rather than opening over it, so one Back from any of them returns to the place under
-- the overlay. OVERLAYS lists each overlay's pages left to right: the line above the table shows them as tabs, each
-- by its place's `lens` (its word there), the one on show lit, and the shoulders move one page along the list, as
-- they move along the tabs at the first place; the page moved to is given what this one was given.
-- A place's `note` is words after its overlay's tabs: a list of texts and "given.<name>" values, joined; nothing
-- where a value it names was not given (an item's page given a guild says "<guild> only").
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
-- An action of a file that one build of the add-on leaves out (tools/build) names no place here: its file adds its id
-- to its places' `actions` as it loads (Nav.Place(name).actions), so where the file is not loaded there is nothing
-- to name and nothing to show.
--
--   Nav.Load({ tabs = TABS, places = PLACES, apart = APART, overlays = OVERLAYS })   sets the table (this file's
--                          own as it loads; a test's, which may leave `apart` out and is then not held to use
--                          everything declared, and `overlays`: its overlays then show a title and no tabs)
--   Nav.Place(name)        the place, with place.name; nil for none
--   Nav.Each(fn)           fn(place) for every place, in no order (a feature that adds an entry to every place's menu)
--   Nav.Tabs()             the tab places' names, in order
--   Nav.Lenses(overlay)    the names of an overlay's pages, left to right; nil where none are listed
--   Nav.Note(place, given) the words of a place's `note` for what it was given; nil for none
--   Nav.Press(place, row, view), Nav.Hold(place, row, view)   the press and the hold for a row: its kind's (the
--                          place's `kinds` by get(row, "what")), else the place's own; nil for none
--   Nav.Filter(press, row, view, given)   the table a press (or a hold) hands the place it opens
--   Nav.Check()            throws, naming every fault at once, where a place names a view or an action nobody
--                          declared, a press or a hold opens no place, a tab is no place or is in an overlay, an
--                          overlay is no name, a page listed for an overlay is no place of it or has no `lens`, a
--                          place of a listed overlay is not on its list, two actions of a place sit on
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
-- The pages of each overlay, left to right (James, 2026-12-11: "listings on the left, sales on the right. They can
-- be tabbed between with L1 and R1 ... when we're looking at a guild specifically, those tabs should be called guild
-- listings and guild sales").
local OVERLAYS = { guild = { "guildListings", "guildSales" }, item = { "itemListings", "itemSales" } }
-- What a guild's row hands the guild's pages, and what a guild's page hands an item's: the item's pages are given
-- the guild for that visit, and their kept choices are as they were at his next ordinary one.
local GUILD = { guild = "row.guild", guildName = "row.guildName" }
local AT_GUILD = { item = "row.item", kind = "row.kind", guild = "given.guild", guildName = "given.guildName" }
local SAME_ITEM = { item = "given.item", guild = "given.guild", guildName = "given.guildName" }
local PLACES = {
  market = { view = "market", tab = "Market", actions = { "buy", "viewListings", "preview", "filters" }, keep = true,
    press = { open = "itemSales", label = "View Sales", filter = { item = "row.item" } },
    -- A saved search's row fills the Market's filters with it (James, 2026-12-19: "When you click on a saved
    -- search, it should pretty much populate all of the filters so that just those items are shown in the regular
    -- market browser"): its press runs an action, opening no place.
    kinds = { search = { press = { run = "applySearch", label = "Show Items" } } } },
  -- No tab: the tabs go round, so one more would move what L1 and R1 open. Over the Market, or any page (Open Short List).
  shortList = { view = "shortList", title = "Short List", actions = { "buy", "viewListings", "preview", "searchShort" },
    press = { open = "itemSales", label = "View Sales", filter = { item = "row.item" } },
    kinds = { thing = { press = { run = "searchShortThing", label = "Search This" } } } },
  scans = { view = "scans", tab = "Scans", actions = { "districts", "viewListings", "reloadUI" },
    press = { open = "guildSales", label = "View Sales", filter = GUILD },
    hold = { open = "guildListings", needs = "guild", filter = GUILD } },
  trades = { view = "trades", tab = "Trades", actions = { "viewListings", "preview" },
    press = { open = "itemSales", label = "View Sales", filter = { item = "row.item", period = "row.period" } } },
  districts = { view = "districts", title = "Districts", actions = { "traderScans", "reloadUI" },
    press = { open = "stalls", label = "View Stalls", filter = { place = "row.place" } } },
  stalls = { view = "stalls", title = "Stalls", note = { "given.place" }, actions = { "viewListings", "reloadUI" },
    press = { open = "guildSales", label = "View Sales", filter = GUILD },
    hold = { open = "guildListings", needs = "guild", filter = GUILD } },
  guildListings = { view = "guildListings", lens = "Guild Listings", overlay = "guild", note = { "given.guildName" },
    actions = { "buy", "viewListings", "preview" },
    press = { open = "itemSales", label = "View Sales", filter = AT_GUILD },
    hold = { open = "itemListings", needs = "item", filter = AT_GUILD } },
  guildSales = { view = "guildSales", lens = "Guild Sales", overlay = "guild", note = { "given.guildName" },
    actions = { "viewListings", "preview" },
    press = { open = "itemSales", label = "View Sales", filter = { item = "row.item", kind = "row.kind",
      guild = "given.guild", guildName = "given.guildName", period = "row.period" } },
    hold = { open = "itemListings", needs = "item", filter = AT_GUILD } },
  itemListings = { view = "itemListings", lens = "Listings", overlay = "item", note = { "given.guildName", " only" },
    actions = { "buy", "preview", "allGuilds" },
    press = { open = "itemSales", label = "View Sales", filter = SAME_ITEM } },
  -- Square held is X here (James, 2026-12-15: "hold square to view the listings ... the same as pressing X").
  itemSales = { view = "itemSales", lens = "Sales", overlay = "item", note = { "given.guildName", " only" },
    actions = { "viewListings", "preview", "allGuilds" },
    press = { open = "itemListings", label = "View Listings", filter = SAME_ITEM },
    hold = { open = "itemListings", needs = "item", filter = SAME_ITEM } },
}
local APART = {
  buyList = "the Buy List's add and remove: the action \"buy\" hands its button on to it by its id",
  card = "the item card: run by its id where no screen can open (the lookup, the trader's own screens)",
  listingsOf = "Square held on an item of a screen of the game's: run by its id (the trader's results and tabs, Create Listing, the lookup's scenes)",
  marketOf = "Triangle held on an item of a screen of the game's whose item is no tooltip's: run by its id (the trader's results and tabs, Create Listing)",
}

local places, tabs, apart, overlays = {}, {}, nil, {}

function Nav.Load(nav)
  places, tabs, apart, overlays = nav.places or {}, nav.tabs or {}, nav.apart, nav.overlays or {}
  for name, place in pairs(places) do
    place.name = name
  end
end

function Nav.Place(name)
  return places[name]
end

function Nav.Each(fn)
  for _, place in pairs(places) do
    fn(place)
  end
end

function Nav.Tabs()
  return tabs
end

function Nav.Lenses(overlay)
  return overlays[overlay]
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

local function Kind(place, row, view)
  local what = place.kinds and row ~= nil and view and view.get and view.get(row, "what")
  return what and place.kinds[what] or nil
end

function Nav.Press(place, row, view)
  local kind = Kind(place, row, view)
  return kind and kind.press or place.press
end

function Nav.Hold(place, row, view)
  local kind = Kind(place, row, view)
  return kind and kind.hold or place.hold
end

function Nav.Filter(press, row, view, given)
  local out = {}
  for name, source in pairs(press.filter or {}) do
    out[name] = Value(source, row, view, given)
  end
  return out
end

function Nav.Note(place, given)
  local note = place.note
  if not note then
    return nil
  end
  local text = ""
  for i = 1, #note do
    local value = Value(note[i], nil, nil, given)
    if value == nil then
      return nil
    end
    text = text .. tostring(value)
  end
  return text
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
  local press, hold = place.press, place.hold
  if press and not places[press.open] and not press.run then
    Say("opens the place \"" .. tostring(press.open) .. "\" on a press, which is no place")
  end
  if hold and not places[hold.open] then
    Say("opens the place \"" .. tostring(hold.open) .. "\" on a hold, which is no place")
  end
  for what, kind in pairs(place.kinds or {}) do
    for _, line in pairs(kind) do
      if line.run and not Actions.Get(line.run) then
        Say("runs the action \"" .. tostring(line.run) .. "\" for a row of the kind " .. what .. ", which nobody declared")
      elseif not line.run and not places[line.open] then
        Say("opens the place \"" .. tostring(line.open) .. "\" for a row of the kind " .. what .. ", which is no place")
      end
    end
  end
  local lenses = type(place.overlay) == "string" and overlays[place.overlay]
  if lenses then
    local listed = false
    for i = 1, #lenses do
      listed = listed or lenses[i] == name
    end
    if not listed then
      Say("is of the overlay \"" .. place.overlay .. "\" and is not among its pages")
    end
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
    for _, kind in pairs(place.kinds or {}) do
      for _, line in pairs(kind) do
        sits[line.run or ""] = true
      end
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
  for overlay, lenses in pairs(overlays) do
    for i = 1, #lenses do
      local page = places[lenses[i]]
      if not page or page.overlay ~= overlay or type(page.lens) ~= "string" then
        faults[#faults + 1] = "the page \"" .. tostring(lenses[i]) .. "\" of the overlay \"" .. tostring(overlay)
          .. "\" is no place of that overlay with a word for its tab"
      end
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

Nav.Load({ tabs = TABS, places = PLACES, apart = APART, overlays = OVERLAYS })

-- Every file has run by the add-on's load event, so every view and action is declared by then.
Signal.On(Loop.LOADED, function()
  Guard.Call("the places of Nav", Nav.Check)
end)

GM.Nav = Nav
