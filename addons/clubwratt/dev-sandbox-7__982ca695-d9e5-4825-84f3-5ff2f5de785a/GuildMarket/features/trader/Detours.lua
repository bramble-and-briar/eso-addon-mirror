-- TraderDetours: from the trader's own screens into the add-on's. Three buttons, each on Triangle held (quinary),
-- each on a group of the game's own (TraderStock):
--   on a results row      "View Listings": the row's item
--   on the Sell tab       "Market": the item under the cursor of his bag
--   on the Listings tab   "Market": the item of his listing under the cursor
-- A press opens the place "itemListings" with given = { item, kind } (the facts' numbers of the link under the
-- cursor, as the item feature's own View Listings gives them), inside the trader's scene (the host "trader"); the
-- shell's Back returns to the tab or the results. Where no screen opens (Nav has no such place, or the shell
-- refuses) the item's card is
-- asked for by its action's id, Actions.Get("card").run(link, place), where a feature declares one: from a
-- results row the place handed over is { given = { total, stack } } of that listing, which the card words as its
-- "Here:" line. An item the facts hold nothing of has neither: one line says so.
--
-- View Listings is in sight with a listing under the results' cursor and no scan, no page turning and no
-- hand-off under way; Market with an item under the tab's cursor.
local GM = GuildMarket
local Log = GM.Log
local Flow = GM.Flow
local TradingHouse = GM.TradingHouse
local Items = GM.Items
local Scan = GM.Scan
local Actions = GM.Actions
local Nav = GM.Nav
local Shell = GM.Shell
local Stock = GM.TraderStock
local TraderHost = GM.TraderHost
local FindDeals = GM.FindDeals

local TraderDetours = {}

TraderDetours.PLACE = "itemListings"

local function Open(link, from, here)
  if not link then
    return
  end
  local item, kind = Items.Find(link)
  if item and Nav.Place(TraderDetours.PLACE) and Shell.Open(TraderDetours.PLACE, { item = item, kind = kind }, { host = TraderHost.NAME }) then
    return
  end
  local card = Actions.Get("card")
  if item and card then
    Log.Add("trader", "no screen for the item under the cursor of %s: its card", from)
    return card.run(link, here)
  end
  Log.Add("trader", "no screen and no card for the item under the cursor of %s", from)
end

Stock.Buttons("results", { { button = "quinary", name = "View Listings",
  shown = function()
    return Stock.Cursor() ~= nil and Scan.Running() == nil and Flow.Running(FindDeals.FLOW) == nil
      and Flow.Running(FindDeals.READ) == nil and Flow.Running("handoff") == nil
  end,
  run = function()
    local slot, link = Stock.Cursor()
    if slot then
      local _, stack, price = TradingHouse.Listing(slot)
      Open(link, "the trader's results", { given = { total = price, stack = stack } })
    end
  end } })

Stock.Buttons("sell", { { button = "quinary", name = "Market",
  shown = function() return Stock.SellItem() ~= nil end,
  run = function() Open(Stock.SellItem(), "the Sell tab") end } })

Stock.Buttons("listings", { { button = "quinary", name = "Market",
  shown = function() return Stock.ListedItem() ~= nil end,
  run = function() Open(Stock.ListedItem(), "the Listings tab") end } })

GM.TraderDetours = TraderDetours
