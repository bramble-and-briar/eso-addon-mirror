-- ItemActions: the item feature's actions.
--   viewListings  Square held, "View Listings": opens `itemListings` of the row's item, read through the view's
--                 get(row, "item") and get(row, "kind"); shows where the row has an item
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

GM.ItemActions = ItemActions
