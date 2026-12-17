-- TraderDetours: from the trader's own screens into the add-on's. Five buttons, three on Triangle held (quinary),
-- each on a group of the game's own (TraderStock):
--   on a results row      "View Listings": the row's item
--   on the Sell tab       "Market": the item under the cursor of his bag; and "View Listings" on Square held
--                         (quaternary), the same press, as Square held is View Listings on every row of the add-on's
--                         own screens. The game's "Search For Item", which held Square held there
--                         (tradinghouse_sell_gamepad.lua:189-203), is taken off the tab's strip (TraderStock's
--                         `takes`): James, 2026-12-13: "when I'm going to sell an item and I'm hovering over it, I'm
--                         tending to hold Square to look for the listings", and of the game's search kept on Square
--                         pressed: "Thats not something we want, we shouldnt need to search within the base game
--                         trader UI"
--   on the Listings tab   "Market": the item of his listing under the cursor; and "View Listings" on Square held,
--                         the same press, the game's "Search For Item" taken off there as well
--                         (tradinghouse_listings_gamepad.lua:155-169): James, 2026-12-16: "when I'm looking at my
--                         listings, there's still a place where Holding Square is searching the trader rather
--                         than opening up our own listings. I want Holding Square to show our own listings"
-- Placed at the load where the part is on (game/Parts, Parts.trader); off, the tabs keep the game's own buttons.
-- A press opens the place "itemListings" with given = { item, kind } (the facts' numbers of the link under the
-- cursor) inside the trader's scene (the host "trader"), by the item feature's action of Square held on an item
-- met on the game's screens, Actions.Get("listingsOf").run(link, from); the shell's Back returns to the tab or the
-- results. Where no screen opens the action shows the item's card: from a results row the place handed over gives
-- { total, stack } of that listing, which the card words as its "Here:" line. An item the facts hold nothing of has
-- neither: one line says so.
--
-- View Listings is in sight with a listing under the results' cursor and no scan and no page turning under way;
-- Market with an item under the tab's cursor.
local GM = GuildMarket
local Flow = GM.Flow
local TradingHouse = GM.TradingHouse
local Scan = GM.Scan
local Actions = GM.Actions
local Stock = GM.TraderStock
local TraderHost = GM.TraderHost
local FindDeals = GM.FindDeals
local Signal = GM.Signal
local Loop = GM.Loop
local Parts = GM.Parts

local TraderDetours = {}

local LISTINGS = "listingsOf"   -- the item feature's action: Square held on an item of the game's screens

local function Open(link, from, here)
  if link then
    Actions.Get(LISTINGS).run(link, { name = from, host = TraderHost.NAME, given = here and here.given })
  end
end

local function Sold()
  return Stock.SellItem() ~= nil
end

local function Sell()
  Open(Stock.SellItem(), "the Sell tab")
end

local function Listed()
  return Stock.ListedItem() ~= nil
end

local function Listing()
  Open(Stock.ListedItem(), "the Listings tab")
end

Signal.On(Loop.LOADED, function()
  if not Parts.trader then
    return
  end
  Stock.Buttons("results", { { button = "quinary", name = "View Listings",
    shown = function()
      return Stock.Cursor() ~= nil and Scan.Running() == nil and Flow.Running(FindDeals.FLOW) == nil
    end,
    run = function()
      local slot, link = Stock.Cursor()
      if slot then
        local _, stack, price = TradingHouse.Listing(slot)
        Open(link, "the trader's results", { given = { total = price, stack = stack } })
      end
    end } })
  Stock.Buttons("sell", { { button = "quinary", name = "Market", shown = Sold, run = Sell },
    { button = "quaternary", name = "View Listings", shown = Sold, run = Sell,
      takes = true } })
  Stock.Buttons("listings", { { button = "quinary", name = "Market", shown = Listed, run = Listing },
    { button = "quaternary", name = "View Listings", shown = Listed, run = Listing,
      takes = true } })
end)

GM.TraderDetours = TraderDetours
