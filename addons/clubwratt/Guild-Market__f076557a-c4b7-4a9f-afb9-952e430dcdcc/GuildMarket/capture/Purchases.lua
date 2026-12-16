-- Purchases: a purchase by the player is booked from the game's own answer, and from nothing else. Whatever any
-- flow is doing, and however late the answer comes, a purchase the game says was made takes its listing out of
-- the standing listings as bought (never as a sale) and one entry of it off the Buy List where one is there
-- (BuyList.Bought: of the same item, kind, guild, stack and price, the entry the Buy List's round has in hand first,
-- else by the end and seller where the entry knows them; of alike entries, one a purchase), both before the one flush that tells the items touched, and is told; one the game never
-- answers is never booked. Its one line says what the Buy List holds after it.
--
--   "purchase booked" (trader, item, kind, stack, price, time, id)
--                              once for each purchase the game answered as made: the trader that sold it (its
--                              number in facts/Traders, added where the trader was never read), the item and its
--                              kind, the stack, the price for the whole stack, when (seconds), and the game's id
--                              of the listing. A purchase whose link is no item the facts can keep is written
--                              to the log and not told
--   "purchase refused" (guildId, id, why)
--                              the game answered a purchase as not made; why: its reason in plain words,
--                              Dealings.NO_GOLD "not enough gold", Dealings.GONE "already gone" or
--                              Dealings.OTHER_REFUSAL "other"
--
-- The low steps of a purchase, registered by name for the flow that buys (its context holds the listing to buy:
-- context.listing = { id, price, link, stack, secondsLeft, seller }, the id as TradingHouse.Listing gives it, and
-- quality and name where the item may be one the facts have not met):
--   "purchase: send"                the purchase's calls for that listing (Dealings.Buy). While the trader
--                                   is busy with another request it waits and tries again, SEND_WAIT_MS at
--                                   most; it ends the flow as "not sent" where the purchase did not go out
--   "purchase: await the booking"   waits for this listing's "purchase booked" (context.booked is then true) and
--                                   goes on; ends the flow as "refused" (context.why is then the game's reason:
--                                   "not enough gold", "already gone" or "other"), or as "no answer" after ANSWER_MS. An
--                                   answer that comes after that is booked all the same
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Flow = GM.Flow
local Dealings = GM.Dealings
local Saved = GM.Saved
local Items = GM.Items
local Reads = GM.Reads
local BuyList = GM.BuyList
local Traders = GM.Traders
local TraderTable = GM.TraderTable

local Purchases = {}

Purchases.ANSWER_MS = 20000
Purchases.SEND_WAIT_MS = 10000
local BUSY_MS = 250

Signal.Declare("purchase booked")
Signal.Declare("purchase refused")

Signal.On("purchase answered", function(bought, guildId, link, stack, price, ends, seller, id, quality, name, guildName, why)
  if not bought then
    Log.Add("buy B01", "the game refused a purchase at guild %s (%s): nothing is booked", guildId, why)
    Signal.Emit("purchase refused", guildId, id, why)
    return
  end
  local now = Clock.Seconds()
  local item, kind = Items.Find(link)
  if not item and name then
    item, kind = Items.Resolve(link, quality, name)
  end
  local held = Reads.Bought(Saved.Purchase(true), guildId, link, stack, price, ends, seller, now, TraderTable.Rank, TraderTable.Near)
  local listed = item and BuyList.Bought(item, kind, guildId, stack, price, ends, seller)
  if listed then
    BuyList.Remove(listed)
  end
  Saved.Flush()
  Log.Add("buy B01", "bought at guild %s: a stack of %s for %s%s; %s %s", guildId, stack, price,
    held and "" or "; the listing was not among those kept", listed and "taken off the Buy List: it now holds" or "the Buy List now holds",
    BuyList.Count())
  local trader = Traders.Number(guildId) or Traders.Resolve(guildId, guildName or "")
  if not item or not trader then
    Log.Add("buy B01", "the purchase is not told: its link is no item, or its trader could not be kept")
    return
  end
  Saved.Flush()
  Signal.Emit("purchase booked", trader, item, kind, stack, price, now, id)
end)

Flow.Step("purchase: send", function(flow, context)
  local listing = context.listing
  local sent, why = Dealings.Buy(listing.id, listing.price, listing.link, listing.stack, listing.secondsLeft, listing.seller,
    listing.quality, listing.name)
  if sent then
    return Flow.NEXT
  end
  context.sendWaited = (context.sendWaited or 0) + BUSY_MS
  if why == "busy" and context.sendWaited <= Purchases.SEND_WAIT_MS then
    return Flow.Wait(BUSY_MS)
  end
  return Flow.End("not sent")
end)

Flow.Step("purchase: await the booking", function(flow, context, signal, guildId, second, third, _, _, _, id)
  if signal == "purchase booked" and id == context.listing.id then
    context.booked = true
    return Flow.NEXT
  elseif signal == "purchase refused" and second == context.listing.id then
    context.why = third
    return Flow.End("refused")
  elseif signal == Flow.TIMEOUT then
    return Flow.End("no answer")
  end
  return Flow.Wait(Purchases.ANSWER_MS, "purchase booked", "purchase refused")
end)

GM.Purchases = Purchases
