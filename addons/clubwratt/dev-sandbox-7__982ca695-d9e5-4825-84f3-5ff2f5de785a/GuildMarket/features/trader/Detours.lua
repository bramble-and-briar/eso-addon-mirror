-- TraderDetours: from the trader's own screens into the add-on's. On the item under the cursor of the results, of
-- the Sell tab and of the Listings tab, the two held buttons the add-on has wherever it meets an item (James,
-- 2026-12-17: "holding square to open the listings, and ... holding triangle to open the market filterd to that
-- item. That should pretty much be the user experience everywhere"), each on a group of the game's own (TraderStock):
--   "View Listings"   Square held (quaternary): the item's Listings, by the item feature's action
--                     Actions.Get("listingsOf").run(link, from), the place "itemListings" given { item, kind }
--   "Market"          Triangle held (quinary): the Market on that item, its name in the search and the cursor on
--                     its row, by the lookup's action Actions.Get("marketOf").run(link, from)
-- On the Browse tab, which has no item, "Market" alone, on the same Triangle held: the add-on's screen on the tab he
-- left, as an ordinary opening (Shell.Home), so that with "Scan on arrival" off he reaches the Market and his Buy List
-- with no search of his own first. The game has no button on that hold there (tradinghouse_browse_gamepad.lua:53-115:
-- its Guild is Triangle pressed), and the Shopping List add-on's is L3, else Square held.
-- The first Market of a visit whose arrival did nothing by itself brings the Buy List's round (Arrival.Opened), by
-- any of these buttons.
-- Both open inside the trader's scene (the host "trader"), and the shell's Back returns to the tab or the results.
-- The game's "Search For Item", which holds Square held on all three (tradinghouse_browseresults_gamepad.lua:387-401,
-- tradinghouse_sell_gamepad.lua:189-203, tradinghouse_listings_gamepad.lua:155-169), is taken off their strips
-- (TraderStock's `takes`): James, 2026-12-13: "when I'm going to sell an item and I'm hovering over it, I'm tending to
-- hold Square to look for the listings", and of the game's search: "Thats not something we want, we shouldnt need to
-- search within the base game trader UI"; 2026-12-16: "when I'm looking at my listings, there's still a place where
-- Holding Square is searching the trader rather than opening up our own listings. I want Holding Square to show our
-- own listings".
-- Placed at the load where the part is on (game/Parts, Parts.trader); off, the tabs keep the game's own buttons.
-- Where no screen opens either action shows the item's card: from a results row the place handed over gives
-- { total, stack } of that listing, which the card words as its "Here:" line. An item the facts hold nothing of has
-- neither: he is told so (the card's refusal, features/item/Card.lua).
--
-- On the results both are in sight with a listing under the cursor and no scan and no page turning under way; on a
-- tab with an item under its cursor. On the Browse tab Market stands whenever the tab's own buttons do, with the setting
-- on or off, at a stall or at a store opened from a banker.
local GM = GuildMarket
local Flow = GM.Flow
local TradingHouse = GM.TradingHouse
local Scan = GM.Scan
local Actions = GM.Actions
local Shell = GM.Shell
local Stock = GM.TraderStock
local TraderHost = GM.TraderHost
local FindDeals = GM.FindDeals
local Arrival = GM.Arrival
local Signal = GM.Signal
local Loop = GM.Loop
local Parts = GM.Parts

local TraderDetours = {}

local LISTINGS = "listingsOf"   -- the item feature's action: Square held on an item of the game's screens
local MARKET = "marketOf"       -- the lookup's action: Triangle held on an item of the game's screens

-- What an action's press on the item under a cursor is: run by its id with the link, from where, inside the trader.
local function Open(action, item, from)
  return function()
    local link, given = item()
    if link then
      Actions.Get(action).run(link, { name = from, host = TraderHost.NAME, given = given })
      if action == MARKET then
        Arrival.Opened()
      end
    end
  end
end

-- The two buttons for one of the trader's groups: item() answers the link under its cursor (and, from a results
-- row, what the card is handed), shown() whether they are in sight.
local function Both(where, from, item, shown)
  Stock.Buttons(where, { { button = "quinary", name = "Market", shown = shown, run = Open(MARKET, item, from) },
    { button = "quaternary", name = "View Listings", shown = shown, run = Open(LISTINGS, item, from), takes = true } })
end

local function Left()
  Shell.Home(TraderHost.NAME)
  Arrival.Opened()
end

Signal.On(Loop.LOADED, function()
  if not Parts.trader then
    return
  end
  Both("results", "the trader's results", function()
    local slot, link = Stock.Cursor()
    if slot then
      local _, stack, price = TradingHouse.Listing(slot)
      return link, { total = price, stack = stack }
    end
  end, function()
    return Stock.Cursor() ~= nil and Scan.Running() == nil and Flow.Running(FindDeals.FLOW) == nil
  end)
  Stock.Buttons("browse", { { button = "quinary", name = "Market", run = Left } })
  Both("sell", "the Sell tab", Stock.SellItem, function() return Stock.SellItem() ~= nil end)
  Both("listings", "the Listings tab", Stock.ListedItem, function() return Stock.ListedItem() ~= nil end)
end)

GM.TraderDetours = TraderDetours
