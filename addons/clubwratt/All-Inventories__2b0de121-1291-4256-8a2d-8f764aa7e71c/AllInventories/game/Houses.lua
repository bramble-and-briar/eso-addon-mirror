-- Houses: the owned house stood in and its placed furnishings (design sections 5 and 8.3).
--
--   Houses.Owned() -> houseId | nil        the house stood in when the account owns it (GetCurrentZoneHouseId,
--                                          IsOwnerOfCurrentHouse); nil elsewhere and in another player's house
--   Houses.NextFurniture(last) -> id | nil GetNextPlacedHousingFurnitureId: the walk of the house stood in
--   Houses.Key(furnitureId) -> key         zo_getSafeId64Key: the furniture's key, the one the removed event names
--   Houses.Link(furnitureId) -> link | nil GetPlacedFurnitureLink's item link; nil for a collectible furnishing,
--                                          which has none (BetterCharacterOverviewScanActions.lua:782-784)
--   Houses.OnPlaced(fn); Houses.OnRemoved(fn)   fn(furnitureId), EVENT_HOUSING_FURNITURE_PLACED / _REMOVED
--   Houses.Unattend()                      both events let go
local AI = AllInventories
local Events = AI.Events

local Houses = {}

function Houses.Owned()
  local houseId = GetCurrentZoneHouseId()
  if houseId and houseId ~= 0 and IsOwnerOfCurrentHouse() then
    return houseId
  end
end

function Houses.NextFurniture(last)
  return GetNextPlacedHousingFurnitureId(last)
end

function Houses.Key(furnitureId)
  return zo_getSafeId64Key(furnitureId)
end

function Houses.Link(furnitureId)
  local link = GetPlacedFurnitureLink(furnitureId, LINK_STYLE_DEFAULT)
  if link ~= "" then
    return link
  end
end

function Houses.OnPlaced(fn)
  Events.On("placed", EVENT_HOUSING_FURNITURE_PLACED, fn)
end

function Houses.OnRemoved(fn)
  Events.On("removed", EVENT_HOUSING_FURNITURE_REMOVED, fn)
end

function Houses.Unattend()
  Events.Off("placed", EVENT_HOUSING_FURNITURE_PLACED)
  Events.Off("removed", EVENT_HOUSING_FURNITURE_REMOVED)
end

AI.Houses = Houses
