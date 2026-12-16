-- Trader: the guild trader, as far as the account's own listings go (design section 5, "Listings"; spike-sources
-- A5). The add-on makes no request of its own: one locks the trader's Search (console-facts, Guild trader). It
-- reads the game's list when the game has fetched it, and what is posted or cancelled off the game's own calls.
--
--   Trader.OnOpen(fn); Trader.OnClose(fn)  EVENT_OPEN_TRADING_HOUSE, EVENT_CLOSE_TRADING_HOUSE
--   Trader.OnAnswer(fn)                    fn(what, ok) for EVENT_TRADING_HOUSE_RESPONSE_RECEIVED of a posting, a
--                                          fetch of his listings or a cancel: what is Trader.POSTED, LISTED or
--                                          CANCELLED; ok when the result is SUCCESS
--   Trader.Hook(onPending, onPost, onCancel)   post-hooks (SecurePostHook) on the game's SetPendingItemPost(bag,
--                                          slot, quantity), RequestPostItemOnTradingHouse(bag, slot, quantity,
--                                          price) and CancelTradingHouseListing(index): read only, after the game's
--                                          own call (guild-market src/game/Dealings.lua:337-349)
--   Trader.Guild() -> guildId | nil        GetCurrentTradingHouseGuildDetails, else GetSelectedTradingHouseGuildId
--                                          (BetterCharacterOverviewScanActions.lua:842-895)
--   Trader.NumListings()                   GetNumTradingHouseListings
--   Trader.Listing(i) -> link, stack, price, secondsLeft   GetTradingHouseListingItemLink, ...ItemInfo
--   Trader.Now() -> seconds                GetTimeStamp
local AI = AllInventories
local Events = AI.Events

local Trader = {}

Trader.POSTED, Trader.LISTED, Trader.CANCELLED = 1, 2, 3

local WHAT = {
  [TRADING_HOUSE_RESULT_POST_PENDING] = Trader.POSTED,
  [TRADING_HOUSE_RESULT_LISTINGS_PENDING] = Trader.LISTED,
  [TRADING_HOUSE_RESULT_CANCEL_SALE_PENDING] = Trader.CANCELLED,
}

function Trader.OnOpen(fn)
  Events.On("traderopen", EVENT_OPEN_TRADING_HOUSE, fn)
end

function Trader.OnClose(fn)
  Events.On("traderclose", EVENT_CLOSE_TRADING_HOUSE, fn)
end

local answered = nil

local function OnResponse(responseType, result)
  local what = WHAT[responseType]
  if what then
    answered(what, result == TRADING_HOUSE_RESULT_SUCCESS)
  end
end

function Trader.OnAnswer(fn)
  answered = fn
  Events.On("traderanswer", EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, OnResponse)
end

function Trader.Hook(onPending, onPost, onCancel)
  Events.Hook(_G, "SetPendingItemPost", "trader pending", onPending)
  Events.Hook(_G, "RequestPostItemOnTradingHouse", "trader post", onPost)
  Events.Hook(_G, "CancelTradingHouseListing", "trader cancel", onCancel)
end

function Trader.Guild()
  local guildId = GetCurrentTradingHouseGuildDetails()
  if not guildId or guildId == 0 then
    guildId = GetSelectedTradingHouseGuildId()
  end
  if guildId and guildId ~= 0 then
    return guildId
  end
end

function Trader.NumListings()
  return GetNumTradingHouseListings()
end

function Trader.Listing(i)
  local _, _, _, stack, _, secondsLeft, price = GetTradingHouseListingItemInfo(i)
  return GetTradingHouseListingItemLink(i, LINK_STYLE_DEFAULT), stack, price, secondsLeft
end

function Trader.Now()
  return GetTimeStamp()
end

AI.Trader = Trader
