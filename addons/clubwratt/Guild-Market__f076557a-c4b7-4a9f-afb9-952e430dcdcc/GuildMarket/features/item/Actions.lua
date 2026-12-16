-- ItemActions: the item feature's actions.
--   viewListings  Square held, "View Listings": opens the Listings of the row's subject, as the place's `hold` in
--                 Nav says (ui/Nav.lua): the place it opens, what that place is given, and the name the row must
--                 answer for the button to show. A place that names no hold has the item's: `itemListings` of the
--                 row's item, read through the view's get(row, "item") and get(row, "kind"); it shows where the
--                 row has an item. So Square held means the same on a row of any subject: an item's row opens the
--                 item's Listings, a guild's row the guild's
--   allGuilds     Triangle, "All Guilds": on an item's page that was given a guild (opened from a guild's page: it
--                 shows that guild's rows), opens the same page of the item with no guild, in its place (the same
--                 overlay), so Back still returns to the guild's page. It shows nowhere else
-- (The card is the action `card`, in features/item/Card.lua.)
local GM = GuildMarket
local Views = GM.Views
local Actions = GM.Actions
local Nav = GM.Nav
local Shell = GM.Shell

local ItemActions = {}

-- What Square held opens where a place names nothing else: the item's Listings of the row's item.
local ITEM = { open = "itemListings", needs = "item", filter = { item = "row.item", kind = "row.kind" } }

local function Hold(place)
  local line = place and Nav.Place(place.name)
  return line and line.hold or ITEM
end

local function Needed(row, place)
  local view = place and Views.Get(place.view)
  if row == nil or not (view and view.get) then
    return nil
  end
  return view.get(row, Hold(place).needs)
end

Actions.Declare({
  id = "viewListings", label = "View Listings", button = "quaternary",
  shows = function(row, place) return Needed(row, place) ~= nil end,
  run = function(row, place)
    local hold = Hold(place)
    Shell.Open(hold.open, Nav.Filter(hold, row, Views.Get(place.view), place.given))
  end,
})

Actions.Declare({
  id = "allGuilds", label = "All Guilds", button = "tertiary", rowless = true,
  shows = function(_, place) return place.given ~= nil and place.given.guild ~= nil end,
  run = function(_, place)
    Shell.Open(place.name, { item = place.given.item, kind = place.given.kind, period = place.given.period })
  end,
})

GM.ItemActions = ItemActions
