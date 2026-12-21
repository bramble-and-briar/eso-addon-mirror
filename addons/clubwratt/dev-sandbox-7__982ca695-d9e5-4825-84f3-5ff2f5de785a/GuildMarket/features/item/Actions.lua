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
--   listingsOf    no button: Square held on an item met on a screen of the game's (the trader's results and
--                 tabs, Create Listing, the chat's history), run by its id, Actions.Get("listingsOf").run(link,
--                 from): the item's Listings, `itemListings` of the link's item, inside the host from.host names
--                 (Shell.Open's options.host), or with none named as the add-on's own scene pushed over the menu on
--                 show; there only with no interaction under way (a scene shown would end it) and room for the push
--                 (PUSH_MB). Where the page cannot open, the item's card, by the action `card` (from handed on: its
--                 `given` words the card's Here line); where the facts hold nothing of the item, neither, and the
--                 card's refusal tells him so. Returns
--                 true where the page opened; else one `ui U22` line says why, from where (from.name). So Square held
--                 is View Listings by one rule wherever the add-on meets an item, its own rows by viewListings
-- (The card is the action `card`, in features/item/Card.lua.)
--
-- Read from the game here, beside the adapters: GetInteractionType (public), as features/lookup reads it.
local GM = GuildMarket
local Log = GM.Log
local Room = GM.Room
local Items = GM.Items
local Views = GM.Views
local Actions = GM.Actions
local Nav = GM.Nav
local Shell = GM.Shell

local ItemActions = {}

-- What Square held opens where a place names nothing else (nor its row's kind: Nav.Hold): the item's Listings of the row's item.
local ITEM = { open = "itemListings", needs = "item", filter = { item = "row.item", kind = "row.kind" } }
-- The room a push of the screen over a menu needs: the game's own save of the menu it hides, billed to the add-ons'
-- pool while a press of an add-on runs (+8.6 to +9.6 MB in the old add-on's console log), and the page's reading;
-- the lookup's push of the Market asks the same (features/lookup, PUSH_MB).
local PUSH_MB = 10

-- Why the item's Listings are not opened for this press; nil where they may be.
local function Barred(item, host)
  local interaction = rawget(_G, "GetInteractionType")
  if not item then
    return "no listing of the item was ever read"
  elseif not Nav.Place(ITEM.open) then
    return "Nav has no place " .. ITEM.open
  elseif host then
    return nil
  elseif not interaction or interaction() ~= INTERACTION_NONE then
    return "a scene shown here would end what the player is doing"
  elseif not Room.For(PUSH_MB) then
    return "no room for the page's reading and the game's save of the menu"
  end
  return nil
end

local function ListingsOf(link, from)
  local item, kind = Items.Find(link)
  local why = Barred(item, from.host)
  if not why then
    if Shell.Open(ITEM.open, { item = item, kind = kind }, from.host and { host = from.host } or nil) then
      return true
    end
    why = "the screen did not open" .. (from.host and " inside " .. from.host or "")
  end
  -- (The card refuses an item the facts hold nothing of, and tells him so itself: features/item/Card.lua.)
  local card = Actions.Get("card")
  local carded = card ~= nil and card.run(link, from) ~= false
  Log.Add("ui U22", "View Listings from %s: %s: %s", tostring(from.name), why,
    carded and "the item's card instead" or "and no card to show")
  return false
end

Actions.Declare({ id = "listingsOf", label = "View Listings", run = ListingsOf })

-- The hold for a row: its kind's or its place's (Nav.Hold), else the item's Listings.
local function Hold(place, row)
  local line = place and Nav.Place(place.name)
  return line and Nav.Hold(line, row, Views.Get(line.view)) or ITEM
end

local function Needed(row, place)
  local view = place and Views.Get(place.view)
  if row == nil or not (view and view.get) then
    return nil
  end
  return view.get(row, Hold(place, row).needs)
end

Actions.Declare({
  id = "viewListings", label = "View Listings", button = "quaternary",
  shows = function(row, place) return Needed(row, place) ~= nil end,
  run = function(row, place)
    local hold = Hold(place, row)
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
