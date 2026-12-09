-- Listed (capture/Own.lua): the player's own listings, kept from the game as the game has them. The account's
-- listings in a guild are read when the game has fetched its list of them itself (the Listings tab; a listing
-- cancelled), never asked for: a request of the add-on's own locks the trader's Search. A listing he posts is
-- added as the game says the posting went through. The store is facts/Own, which the Create Listing and Listings
-- screens read (Own.Open, Own.Read, Own.At).
--
--   "own listings read" (guildId, count)     the guild's list was written anew from the game's
--   "own listing posted" (guildId, item, kind, stack, price)
--                                            a listing he posted was added to the guild's list
--   Listed.RUN_S                             30 days: how long a listing runs from its posting
--
-- An item folded into another takes its listings out of the lists (Own.Forget): they come back, under the item
-- they now are, with the game's next list.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local TradingHouse = GM.TradingHouse
local Saved = GM.Saved
local Items = GM.Items
local Own = GM.Own

local Listed = {}

Listed.RUN_S = 30 * 86400

Signal.Declare("own listings read")
Signal.Declare("own listing posted")

Signal.On("own listings came", function(guildId, count)
  local now = Clock.Seconds()
  local kept = 0
  Own.Begin(guildId, now)
  for i = 1, count do
    local link, stack, price, secondsLeft, quality, name = TradingHouse.OwnListing(i)
    local item, kind = nil, nil
    if link then
      item, kind = Items.Resolve(link, quality, name)
    end
    if item and Own.Add(item, kind, stack, price, now + secondsLeft) then
      kept = kept + 1
    end
  end
  Own.End()
  Saved.Flush()
  Log.Add("capture", "own listings at guild %s: %s read off the game's list of %s", guildId, kept, count)
  Signal.Emit("own listings read", guildId, kept)
end)

Signal.On("listing posted", function(guildId, link, stack, price, quality, name)
  local item, kind = Items.Resolve(link, quality, name)
  if item and Own.Post(guildId, item, kind, stack, price, Clock.Seconds() + Listed.RUN_S) then
    Saved.Flush()
    Signal.Emit("own listing posted", guildId, item, kind, stack, price)
  end
end)

Signal.On("item folded", function(from)
  if Own.Forget(from) > 0 then
    Saved.Flush()
  end
end)

GM.Listed = Listed
