-- ShoppingAction: the first entry of a row's Actions list (D-pad Left on a row: ui/Actions.lua's Menu), "Add to
-- Shopping List", or "Remove from Shopping List" where the row's item is on the active list already. It shows on a
-- row that has an item (the view's get(row, "item"), the contract the preview and View Listings read). Add puts on
-- the link of the row's own listing (get(row, "link")); Remove takes off every entry of the row's item
-- (ShoppingList.Remove), so the row is off as it shows. The list's own change event then tells the Market
-- (ShoppingList.CHANGED); the cursor stays where it was.
--
-- Declared only where the Shopping List add-on is loaded in the API Guild Market takes; as the add-on loads, the id
-- is added to the `menu` of every place whose view answers for its rows (get), so every page whose rows are items
-- has it (James: "when I'm hovering over a row anywhere in the UI, it should have that functionality. Pretty much
-- all of our views should have uniform functionality if applicable"), a row that is no item shows no entry, and
-- where the library is absent no place names it and nothing shows.
--
-- The marks follow the list: at each change the library tells (ShoppingList.CHANGED), the place on show is asked
-- again (Shell.Again: the cursor and the window stay) where its view answers for its rows, the places this entry
-- is on, so every page whose rows are items draws the Shopping List's mark before its names afresh
-- (Colours.Marked), from this one rule.
local GM = GuildMarket
local Signal = GM.Signal
local Loop = GM.Loop
local Items = GM.Items
local Views = GM.Views
local Actions = GM.Actions
local Nav = GM.Nav
local Shell = GM.Shell
local ShoppingList = GM.ShoppingList

local ShoppingAction = {}

local ID = "shoppingList"

local function Get(row, place, name)
  local view = place and Views.Get(place.view)
  return view and view.get and view.get(row, name) or nil
end

local function Item(row, place)
  local item = Get(row, place, "item")
  return type(item) == "number" and item > 0 and item or nil
end

if ShoppingList.Present() then
  Actions.Declare({
    id = ID, menu = true,
    label = function(row, place)
      return ShoppingList.Holds(Item(row, place)) and "Remove from Shopping List" or "Add to Shopping List"
    end,
    shows = function(row, place)
      local item = Item(row, place)
      return item ~= nil and (ShoppingList.Holds(item) or Get(row, place, "link") ~= nil)
    end,
    run = function(row, place)
      local item = Item(row, place)
      if ShoppingList.Holds(item) then
        ShoppingList.Remove(item)
      else
        local link = Get(row, place, "link")
        if link then
          ShoppingList.Add(link)
        end
      end
    end,
  })

  Signal.On(Loop.LOADED, function()
    Nav.Each(function(place)
      local view = Views.Get(place.view)
      if view and view.get then
        place.menu = place.menu or {}
        place.menu[#place.menu + 1] = ID
      end
    end)
  end)

  Signal.On(ShoppingList.CHANGED, function()
    local place = Shell.Place()
    local view = place and Views.Get(place.view)
    if view and view.get then
      Shell.Again()
    end
  end)
end

GM.ShoppingAction = ShoppingAction
