-- ItemActions: the item feature's actions.
--   viewListings  Square held, "View Listings": opens `itemListings` of the row's item, read through the view's
--                 get(row, "item") and get(row, "kind"); shows where the row has an item
--   byPrice       secondary, "By Price", rowless: opens `byPrice` of the place's own item (given.item)
--   eachListing   secondary, "Each Listing", rowless: back to the Listings By Price was opened over
-- (The card is the action `card`, in features/item/Card.lua.)
local GM = GuildMarket
local Views = GM.Views
local Actions = GM.Actions
local Shell = GM.Shell

local ItemActions = {}

local function ItemOf(row, place)
  local view = place and Views.Get(place.view)
  if row == nil or not (view and view.get) then
    return nil
  end
  return view.get(row, "item"), view.get(row, "kind")
end

Actions.Declare({
  id = "viewListings", label = "View Listings", button = "quaternary",
  shows = function(row, place) return ItemOf(row, place) ~= nil end,
  run = function(row, place)
    local item, kind = ItemOf(row, place)
    Shell.Open("itemListings", { item = item, kind = kind })
  end,
})

Actions.Declare({
  id = "byPrice", label = "By Price", button = "secondary", rowless = true,
  shows = function(_, place) return place.given ~= nil and place.given.item ~= nil end,
  run = function(_, place) Shell.Open("byPrice", { item = place.given.item, kind = place.given.kind }) end,
})

Actions.Declare({
  id = "eachListing", label = "Each Listing", button = "secondary", rowless = true,
  run = function() Shell.Back() end,
})

GM.ItemActions = ItemActions
