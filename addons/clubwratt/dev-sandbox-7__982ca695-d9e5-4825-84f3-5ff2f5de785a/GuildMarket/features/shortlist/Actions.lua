-- ShortActions: the Short List's two entries of a row's Actions list (D-pad Left: ui/Actions.lua's Menu), on every page
-- whose view answers for its rows, after every entry that stood there before them, so none he knows moves (this feature
-- loads after features/market, whose entries are added as the add-on loads too):
--   "shortList"       "Add to Short List", or "Remove from Short List" where it is on it: of a row that has an item, that
--                     item (the link of the row's own listing put on; every entry of the item taken off, as the Shopping
--                     List's entry does: ShoppingAction); of a saved search's line, that search
--   "openShortList"   "Open Short List": the page (features/market/ShortView.lua) over the place on show, from any row
--                     while something is on it
-- As the add-on loads the library is told that Guild Market can search the Short List by itself (AnnounceShort).
-- Declared only where the Shopping List add-on keeps a Short List (its API 4). The green star before a name follows it at
-- once: the place on show is asked again as the Short List changes.
local GM = GuildMarket
local Signal = GM.Signal
local Loop = GM.Loop
local Views = GM.Views
local Actions = GM.Actions
local Nav = GM.Nav
local Shell = GM.Shell
local ShoppingList = GM.ShoppingList

local ShortActions = {}

local PAGE = "shortList"

local function Get(row, place, name)
  local view = place and Views.Get(place.view)
  return view and view.get and view.get(row, name) or nil
end

-- The item a row stands for, or the id of the saved search its line does; nil for neither.
local function Item(row, place)
  local item = Get(row, place, "item")
  return type(item) == "number" and item > 0 and item or nil
end

local function Search(row, place)
  return Get(row, place, "what") == "search" and Get(row, place, "search") or Get(row, place, "shortSearch")
end

local function Holds(row, place)
  local search = Search(row, place)
  if search then
    return ShoppingList.HoldsShortSearch(search)
  end
  local item = Item(row, place)
  return item ~= nil and ShoppingList.HoldsShort(item)
end

if ShoppingList.Shorting() then
  Actions.Declare({
    id = "shortList", menu = true,
    label = function(row, place)
      return Holds(row, place) and "Remove from Short List" or "Add to Short List"
    end,
    shows = function(row, place)
      return Search(row, place) ~= nil or Item(row, place) ~= nil and Get(row, place, "link") ~= nil or Holds(row, place)
        or Get(row, place, "short") ~= nil
    end,
    run = function(row, place)
      local search, item, link = Search(row, place), Item(row, place), Get(row, place, "link")
      if search then
        local change = Holds(row, place) and ShoppingList.RemoveShortSearch or ShoppingList.AddShortSearch
        change(search)
      elseif item and Holds(row, place) then
        ShoppingList.RemoveShort(item)
      elseif link then
        ShoppingList.AddShort(link)
      end
    end,
  })

  Actions.Declare({
    id = "openShortList", menu = true, label = "Open Short List",
    shows = function(_, place) return place.name ~= PAGE and ShoppingList.ShortCount() > 0 end,
    run = function() Shell.Open(PAGE, nil) end,
  })

  Signal.On(Loop.LOADED, function()
    ShoppingList.AnnounceShort()
    Nav.Each(function(place)
      local view = Views.Get(place.view)
      if view and view.get then
        place.menu = place.menu or {}
        place.menu[#place.menu + 1] = "shortList"
        place.menu[#place.menu + 1] = "openShortList"
      end
    end)
  end)

  Signal.On(ShoppingList.SHORT_CHANGED, function()
    local place = Shell.Place()
    local view = place and Views.Get(place.view)
    if view and view.get then
      Shell.Again()
    end
  end)
end

GM.ShortActions = ShortActions
