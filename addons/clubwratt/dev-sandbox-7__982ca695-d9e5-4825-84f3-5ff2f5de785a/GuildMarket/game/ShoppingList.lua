-- ShoppingList: the Shopping List add-on, read and written for Guild Market: the one file of Guild Market that names
-- it. The add-on (the library "ShoppingList", named under ## OptionalDependsOn) keeps the player's lists, one of
-- them active; Guild Market keeps no copy of them and reads the active list from it each time it is needed.
-- It is used where its API is ShoppingList.API or later (its global's API field); anywhere else it reads as absent,
-- and the Market loads and works with no Shopping List tick and no Actions list.
--
--   ShoppingList.API          2, the library's API this file is written to (its README, "API")
--   ShoppingList.CHANGED      "shopping list changed" (change, listId): told after the library told a change of
--                             the active list (an item added, updated or removed, the list deleted) or of which list
--                             is active ("active"), whoever made it: Guild Market, the library's own screen, another
--                             add-on. A change of another list is not told
--   ShoppingList.Present()    whether the library is loaded in that API: decided as this file runs, after the
--                             library's files (the optional dependency loads it first)
--   ShoppingList.Found()      what was found of it, for the line the Market writes as the add-on loads: whether its
--                             global is there, the API it says, and where it is used, how many entries its active
--                             list holds
--   ShoppingList.Keyed(find, size)   how an entry's link is known as one of Guild Market's items, handed in once as
--                             the add-on loads (the items are the facts', a layer above this one): find(link) -> the
--                             item, nil where the facts hold none for it that is a row (none, or one folded);
--                             size() -> how many items the facts hold, which grows as a scan, a search or a sale
--                             shows new ones
--   ShoppingList.Items(into)  fills into (emptied first) with the items of the active list that a scan, a search or
--                             a sale has shown (find of each entry's link), each once, in the list's order.
--                             Returns how many, then the list's entries, then those that meet no item yet
--   ShoppingList.Count(fresh) how many items Items gave at its last walk; walked again at the first ask after a
--                             change, and with `fresh` where an entry met no item then and the facts have gained
--                             items since (a scan may have shown it): a reading and Holds ask fresh, the count
--                             drawn at a touch does not
--   ShoppingList.Holds(item)  whether an entry of the active list is of that item (any of its kinds): a lookup in
--                             the set of items the last walk met, the list walked again first only where Count
--                             would walk it (a change, Forget, or an entry met by none while the facts have gained
--                             items), so a page of rows drawn asks the library nothing per row. False where the
--                             library is absent
--   ShoppingList.Marked(item) whether a page draws the Shopping List's asterisk before the item: Holds, or a saved
--                             search of the active list finds it, as the finder handed in says (Finds). False where
--                             the library is absent
--   ShoppingList.Version()    a number that moves at each change the library told of the active list, or of which
--                             list is active, before CHANGED is told: what a holder of something read from the list
--                             compares, whichever listener of CHANGED runs first
--   ShoppingList.Finds(fn)    how the saved searches are held to an item, handed in once as the add-on loads (the
--                             Market's rule, features/market, a layer above this one): fn(item) -> true where a
--                             saved search of the active list finds the item
--   ShoppingList.Forget()     the last walk is let go, so the next ask walks the list again: the facts folded an
--                             item into another, and a link may find another item now
--   ShoppingList.Add(link)    puts the link's item on the active list; where none is active, makes one first, named
--                             "GM Shopping List" (James: "GM shopping list" by default, "2" and on where that is
--                             taken), not the library's own "Shopping List", which says nothing of where it came
--                             from in another add-on's list of lists; the library makes it active, as its first
--                             list. True where it was put on, else false and the library's reason. Guild Market
--                             reads no list's name and holds no list but the active one (by its id), so a list
--                             renamed in another add-on changes nothing here: every word Guild Market shows says
--                             "Shopping List"
--   ShoppingList.Remove(item) takes every entry of the item off the active list (a gear item's entries of each
--                             quality alike); how many went
--   ShoppingList.Searching()  whether the library keeps saved searches (its API 3 or later, ShoppingList.SEARCHES)
--   ShoppingList.Searches(into)   fills into (emptied first) with the active list's saved searches as the library
--                             hands them over, { searchId, label, search } each a copy, in the list's order; how
--                             many. None where the library keeps none or no list is active
--   ShoppingList.Search(id)   the active list's saved search of that id as Searches gives it; nil for none
--   ShoppingList.AddSearch(search)   puts a copy of a trader's search (game/TradeSearch) on the active list, a list
--                             made first where none is active (as Add makes one). Returns added, the library's
--                             reason, and the search's id (also where it was there already: \"already\")
--   ShoppingList.ReplaceSearch(id, search)   the active list's search of that id becomes this one: nothing where
--                             they are the same (true, \"same\", id); else the old taken off and the new put on (the
--                             library keeps no change in place, so it goes to the list's end); where the library
--                             refuses the new one, the old is put back. Returns as AddSearch
--   ShoppingList.RemoveSearch(id)   takes the active list's search of that id off; whether it went
--
-- Cost: the library hands each entry over as a new table (its GetEntries), so each walk (Items) and each Remove
-- makes one table an entry; a walk runs at the first ask after a change, a fold or the facts' growth past an entry
-- met by none, and a Remove at a press, never per row drawn. Held between walks: the set of the items met (a key an
-- item of the active list) and the list of them Count walks into, both reused.
--
-- In the log, a "ui:" line at each change of the active list. Its change event is registered as the add-on loads;
-- the line that says what was found is the Market's (market/ShoppingAction.lua), written once the log's switch is
-- told, which is after this layer hears the add-on loaded.
local GM = GuildMarket
local Log = GM.Log
local Guard = GM.Guard
local Signal = GM.Signal
local Loop = GM.Loop

local ShoppingList = {}

ShoppingList.API = 2
ShoppingList.SEARCHES = 3
ShoppingList.CHANGED = "shopping list changed"
local NAME = "GM Shopping List"   -- the name of a list Guild Market makes (Add)

-- The library's global where it is loaded in an API this file takes; nil else.
local function Library()
  local lib = rawget(_G, "ShoppingList")
  if type(lib) == "table" and type(lib.API) == "number" and lib.API >= ShoppingList.API then
    return lib
  end
  return nil
end

local present = Library() ~= nil
local find, size = nil, nil  -- how an entry's link is known as an item, and how many items there are (Keyed)
local finds = nil            -- whether a saved search of the active list finds an item (Finds)
local version = 0            -- moved at each change told (Version)
local count = nil            -- what Count answers; nil after a change, until the next ask works it out
local unknown, known = 0, 0  -- at the last walk: the entries that met no item, and how many items the facts held
local met = {}               -- the items the last walk met, a key each (Holds reads it)
local scratch = {}           -- scratch of Count's walk

function ShoppingList.Present()
  return present
end

function ShoppingList.Keyed(findItem, items)
  find, size = findItem, items
end

function ShoppingList.Items(into)
  for i = #into, 1, -1 do
    into[i] = nil
  end
  for item in pairs(met) do
    met[item] = nil
  end
  local entries = Library().GetEntries()
  unknown, known = 0, size()
  for i = 1, #entries do
    local item = find(entries[i].itemLink)
    if not item then
      unknown = unknown + 1
    elseif not met[item] then
      met[item] = true
      into[#into + 1] = item
    end
  end
  count = #into
  return count, #entries, unknown
end

-- Whether an entry met no item at the last walk and the facts have gained items since.
local function Stale()
  return count ~= nil and unknown > 0 and size() ~= known
end

function ShoppingList.Count(fresh)
  if not count or (fresh and Stale()) then
    ShoppingList.Items(scratch)
  end
  return count
end

function ShoppingList.Holds(item)
  if not present then
    return false
  end
  ShoppingList.Count(true)
  return met[item] == true
end

function ShoppingList.Marked(item)
  return ShoppingList.Holds(item) or (present and finds ~= nil and finds(item) == true)
end

function ShoppingList.Version()
  return version
end

function ShoppingList.Finds(fn)
  finds = fn
end

function ShoppingList.Forget()
  count = nil
end

-- A name as Furnishing Catalog compares two lists' names (the one add-on that keeps them apart): spaces round it and
-- case aside. NAME is plain letters, so string.lower is enough to meet any name the same as one of its numbers.
local function Plain(name)
  return string.lower((string.gsub(tostring(name), "^%s*(.-)%s*$", "%1")))
end

-- NAME, else NAME 2, 3, ...: the first that no list of the library's is named, as Plain compares them.
local function FreeName(lib)
  local taken, lists = {}, lib.GetLists()
  for i = 1, #lists do
    taken[Plain(lists[i].name)] = true
  end
  local name, n = NAME, 1
  while taken[Plain(name)] do
    n = n + 1
    name = NAME .. " " .. n
  end
  return name
end

-- The active list's id, a list made first where none is active.
local function ActiveList(lib)
  if not lib.GetActiveListId() then
    local name = FreeName(lib)
    if lib.CreateList(name) then
      Log.Add("ui U05", "the Shopping List add-on had no list: made %s", name)
    end
  end
  return lib.GetActiveListId()
end

function ShoppingList.Add(link)
  local lib = Library()
  ActiveList(lib)
  local added, reason = lib.AddItem(link)
  return added == true, reason
end

-- The library where it keeps saved searches; nil else.
local function Searcher()
  local lib = Library()
  return lib and lib.API >= ShoppingList.SEARCHES and type(lib.GetSearches) == "function" and lib or nil
end

function ShoppingList.Searching()
  return present and Searcher() ~= nil
end

function ShoppingList.Searches(into)
  for i = #into, 1, -1 do
    into[i] = nil
  end
  local lib = present and Searcher()
  local listId = lib and lib.GetActiveListId()
  if not listId then
    return 0
  end
  local searches = lib.GetSearches(listId)
  for i = 1, #searches do
    into[i] = searches[i]
  end
  return #searches
end

function ShoppingList.Search(id)
  local lib = present and Searcher()
  local listId = lib and lib.GetActiveListId()
  local searches = listId and lib.GetSearches(listId) or {}
  for i = 1, #searches do
    if searches[i].searchId == id then
      return searches[i]
    end
  end
  return nil
end

function ShoppingList.AddSearch(search)
  local lib = Searcher()
  local added, reason, id = lib.AddSearch(search, ActiveList(lib))
  return added == true, reason, id
end

function ShoppingList.RemoveSearch(id)
  local lib = Searcher()
  local listId = lib.GetActiveListId()
  return listId ~= nil and lib.RemoveSearch(id, listId) == true
end

function ShoppingList.ReplaceSearch(id, search)
  local lib = Searcher()
  local listId = lib.GetActiveListId()
  local old = ShoppingList.Search(id)
  if not old then
    return ShoppingList.AddSearch(search)
  elseif lib.FindSearch(search, listId) == id then
    return true, "same", id
  end
  lib.RemoveSearch(id, listId)
  local added, reason, newId = lib.AddSearch(search, listId)
  if added ~= true and reason ~= "already" then
    lib.AddSearch(old.search, listId, { label = old.label })
  end
  return added == true, reason, newId
end

function ShoppingList.Remove(item)
  local lib, gone = Library(), 0
  local entries = lib.GetEntries()
  for i = 1, #entries do
    if find(entries[i].itemLink) == item and lib.RemoveItem(entries[i].itemLink) then
      gone = gone + 1
    end
  end
  return gone
end

-- The library's change event: fn(change, listId, itemLink), each listener in its own protected call.
local function Changed(change, listId)
  local lib = Library()
  if change ~= "active" and listId ~= lib.GetActiveListId() then
    return
  end
  count, version = nil, version + 1
  Log.Add("ui U05", "the Shopping List changed (%s on its list %s): %s items known here", change, tostring(listId),
    ShoppingList.Count())
  Signal.Emit(ShoppingList.CHANGED, change, listId)
end

Signal.Declare(ShoppingList.CHANGED)

function ShoppingList.Found()
  local lib = rawget(_G, "ShoppingList")
  if type(lib) ~= "table" then
    return false, nil, nil
  end
  return true, lib.API, present and #lib.GetEntries() or nil
end

Signal.On(Loop.LOADED, function()
  if present then
    local lib = Library()
    lib.RegisterCallback(lib.EVENT_CHANGED, Guard.Wrap("the Shopping List's change", Changed))
  end
end)

GM.ShoppingList = ShoppingList
