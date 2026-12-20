-- Dealings: the player's own dealings at the guild trader the adapter TradingHouse holds open: a purchase, a
-- posting, a cancel, his own listings, and what a seller keeps. It turns the game's answers to them into signals
-- and sends the purchase the game's own way. TradingHouse holds the visit, the search and the screen; nothing else
-- in the add-on reads or calls these parts of the trading house.
--
-- A purchase. The game's answer names no listing, so the listing is taken as it is made pending (by its slot or
-- by its id, by anyone) and kept as the purchase is confirmed; the answer then finds it, however late it comes.
--   "purchase answered" (bought, guildId, link, stack, price, ends, seller, id, quality, name, guildName, why)
--                                          the game answered a purchase that was confirmed: bought or refused. The
--                                          quality and name are there where the listing was taken off the page;
--                                          why: a refusal's reason in plain words (below), nothing where it
--                                          was bought
--   "purchase pending"                     a listing was made pending a purchase (by its slot or its id) and known
--   "purchase sent"                        a purchase made pending was confirmed (ConfirmPendingItemPurchase): the
--                                          request is out, its answer to come
--   "purchase not sent" (id, code)         a purchase confirmed that the game may not have sent: an error
--                                          (EVENT_TRADING_HOUSE_ERROR, code) came before the game said it awaits the
--                                          purchase's answer, as it does for a request made while another is out
--                                          (TradingHouse.Unheard; console.log 118056, "error 14" twice). Told once a
--                                          confirm. The error may be another request's, so the purchase stays the one
--                                          an answer books, however late; it is held back no longer
--   Dealings.Unsent(id) -> true or false   whether the purchase of that id confirmed last is still taken as not
--                                          sent: told "purchase not sent", and since then neither said awaited nor
--                                          answered. Its caller sends it again only while this holds
--   "purchase given up" (id)               the game's own time-out of a purchase confirmed: no answer is awaited
--                                          now, so the next purchase is not held back (an answer that still comes
--                                          is booked as above)
--   a refusal's words                      the game's answer to a purchase (a TRADING_HOUSE_RESULT_*) in plain
--                                          words: Dealings.NO_GOLD "not enough gold" (CANT_AFFORD_BUYPRICE),
--                                          Dealings.GONE "already gone" (ITEM_NOT_FOUND), Dealings.OTHER_REFUSAL
--                                          "other" (any other refusal); nothing for SUCCESS
--   Dealings.Buy(id, price, link, stack, secondsLeft, seller [, quality, name]) -> true, or false and why
--                                          the purchase's calls for a listing by the game's id of it: clear the
--                                          pending purchase, set it by id and price, confirm. His purchase goes
--                                          first: a search of the add-on's own that the game still holds unsent
--                                          is taken back before it (TradingHouse.Yield). Refused: "busy" (the
--                                          trader awaits another answer, or holds a search of his unsent),
--                                          "unanswered" (the game still awaits the answer of the purchase before
--                                          it), "not pending"
--   Dealings.Awaited() -> true or false    whether the game awaits the answer of a purchase confirmed at this
--                                          visit and has not given it up: read off the game's own trader, never
--                                          remembered, so nothing is held back for an answer the game itself no
--                                          longer waits for
--   Dealings.Trace() -> text               what the trader said from the last purchase's confirm on, each with its
--                                          milliseconds after it (awaiting, answer, gave up, error, a search
--                                          sent), led by what it awaited as the confirm was made: for the one line
--                                          of a purchase's end. A QUESTION'S LINE, to go once it is answered: what
--                                          becomes of a purchase the game never answers (console.log 60783-60797),
--                                          and whether the game says it awaits a purchase inside the confirm
--
-- The account's own listings, read when the game has fetched them itself (a request of the add-on's own locks the
-- trader's Search), and a listing as it is posted:
--   "own listings came" (guildId, count)   the game's list is current: just fetched, or just one shorter
--   Dealings.OwnListing(i) -> link, stack, price, secondsLeft, quality, name
--   "listing posted" (guildId, link, stack, price, quality, name)   the game said the posting went through
--                                          (EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, TRADING_HOUSE_RESULT_POST_PENDING,
--                                          SUCCESS: the sign the game's keyboard trader and the old add-on take).
--                                          What was posted is what the game's Create Listing sent with the post
--                                          (RequestPostItemOnTradingHouse: the bag slot, the stack, the price), the
--                                          item read off that slot as it is sent, or, where the slot reads empty
--                                          then, as the item was made pending (SetPendingItemPost, as the screen's
--                                          confirmation opens). A post refused, never answered (the game's time-out)
--                                          or never sent (the screen backed out of) tells nothing and leaves nothing
--                                          noted; one that went through with nothing seen sent writes one line
--
--   "listing cancelled" (guildId, link, stack, price, secondsLeft, quality, name)   the game said a listing he took
--                                          down is gone (CANCEL_SALE_PENDING, SUCCESS), told before the "own listings
--                                          came" of the same answer. Which listing is read off the game's list at
--                                          the index the cancel was sent for (CancelTradingHouseListing, as the
--                                          gamepad's Remove does), as it is sent, with the game's id of it; at the
--                                          answer the list must no longer hold that id, else nothing is told and one
--                                          line says so. A cancel refused or never answered tells nothing
--
--   Dealings.Keep() -> share               what a seller keeps of a price here after the listing fee and the
--                                          trader's cut (0 to 1); nothing where the game gives none
--
-- How it listens: the game's answers and time-outs through Events, and post-hooks (Events.Hook: they run after
-- the game's own call and touch nothing of it) on the engine's SetPendingItemPurchase,
-- SetPendingItemPurchaseByItemUniqueId, ClearPendingItemPurchase, ConfirmPendingItemPurchase, SetPendingItemPost,
-- RequestPostItemOnTradingHouse and CancelTradingHouseListing. They are placed as the first trader opens, the
-- moment TradingHouse places its own.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Events = GM.Events
local TradingHouse = GM.TradingHouse

local Dealings = {}

local KEEP_PROBE = 1000000

Signal.Declare("purchase answered")
Signal.Declare("purchase pending")
Signal.Declare("purchase sent")
Signal.Declare("purchase given up")
Signal.Declare("purchase not sent")
Signal.Declare("own listings came")
Signal.Declare("listing posted")
Signal.Declare("listing cancelled")

local attached = false
-- The listing pending a purchase, the one whose purchase was confirmed, and the posting sent.
local pending = { live = false }
local sent = { live = false }
local posting = { live = false }
local noted = { slot = nil }    -- the item made pending a post (SetPendingItemPost), as the confirmation opened
local cancelling = { live = false }   -- the listing a cancel was sent for, read off the game's list as it was sent
local buying = { live = false }
local heardAt = nil              -- when the game last said it awaits a purchase's answer (ms)

local Key = TradingHouse.Key

-- What the trader said since the last confirm: the words and the milliseconds after it, TRACE_MOST at most, while
-- TRACE_MS last.
local TRACE_MOST, TRACE_MS = 12, 60000
local trace = { live = false, at = 0, count = 0, before = "", words = {}, ms = {}, byUs = false }
-- A TRADING_HOUSE_RESULT_* that names a request, in a word.
local function Kind(responseType)
  return responseType == TRADING_HOUSE_RESULT_PURCHASE_PENDING and "purchase"
    or responseType == TRADING_HOUSE_RESULT_SEARCH_PENDING and "search"
    or responseType == TRADING_HOUSE_RESULT_POST_PENDING and "posting"
    or responseType == TRADING_HOUSE_RESULT_CANCEL_SALE_PENDING and "cancel"
    or responseType == TRADING_HOUSE_RESULT_LISTINGS_PENDING and "his listings" or tostring(responseType)
end

-- (Called while trace.live: the words are made only for a purchase's own minute.)
local function Note(word, value)
  local after = Clock.Ms() - trace.at
  if after > TRACE_MS or trace.count >= TRACE_MOST then
    trace.live = false
    return
  end
  trace.count = trace.count + 1
  trace.words[trace.count], trace.ms[trace.count] = word .. " " .. value, after
end

-- Begun before the confirm where the add-on makes it (Dealings.Buy), so that what the trader awaited is read
-- before the purchase; as it is seen made (the hook) where the game's own screen makes it.
local function BeginTrace(byUs)
  if trace.byUs and not byUs then
    trace.byUs = false          -- (the hook of the confirm Dealings.Buy is making: begun already)
    return
  end
  local what, _, lock, queued = TradingHouse.Awaits()
  local unheard = TradingHouse.Unheard()
  trace.live, trace.at, trace.count, trace.byUs = true, Clock.Ms(), 0, byUs
  trace.before = string.format("the trader awaited %s%s, %s, its search cooldown at %.0f ms%s", what or "nothing",
    lock and (" (" .. lock .. ")") or "", queued and "a search waiting to be sent" or "no search waiting",
    TradingHouse.Cooldown() or 0, unheard and string.format(", a request sent %.0f ms before not yet said awaited", unheard) or "")
end

function Dealings.Trace()
  local text = "at the confirm " .. trace.before
  for i = 1, trace.count do
    text = text .. string.format("%s %s +%.0f ms", i == 1 and "; then" or ",", trace.words[i], trace.ms[i])
  end
  return trace.count == 0 and text .. "; then nothing" or text
end

local function Fill(record, link, stack, price, secondsLeft, seller, id, since, quality, name)
  local guildId, guildName = TradingHouse.Open()
  record.live, record.guildId, record.guildName, record.link, record.stack, record.price = true, guildId, guildName or "", link, stack, price
  record.ends, record.seller, record.id, record.quality, record.name = since + secondsLeft, seller, id, quality, name
end

-- The slot's listing on the page the results list holds, as the page came: false where the slot holds none (or
-- one of the guild's own items).
local function FillFromSlot(record, slot)
  local link, stack, price, quality, name, seller, secondsLeft, id = TradingHouse.Listing(slot)
  if not link then
    return false
  end
  Fill(record, link, stack, price, secondsLeft, seller, id, select(6, TradingHouse.Search()), quality, name)
  return true
end

local function OnPendingBySlot(slot)
  pending.live = false
  if slot and FillFromSlot(pending, slot) then
    Signal.Emit("purchase pending")
  end
end

-- The slot of the listing of that id on the page the results list holds, or nothing.
local function OnPage(key)
  for slot = 1, TradingHouse.Slots() do
    if select(8, TradingHouse.Listing(slot)) == key then
      return slot
    end
  end
  return nil
end

local function OnPendingById(id, price)
  pending.live = false
  if buying.live then
    Fill(pending, buying.link, buying.stack, price, buying.secondsLeft, buying.seller, Key(id), Clock.Seconds(),
      buying.quality, buying.name)
    Signal.Emit("purchase pending")
    return
  end
  local slot = OnPage(Key(id))
  if slot and FillFromSlot(pending, slot) then
    Signal.Emit("purchase pending")
  elseif not slot then
    Log.Add("buy B01", "a purchase was made pending by a listing's id that the page on show does not hold: it cannot be booked")
  end
end

local function OnPendingCleared()
  pending.live = false
end

local function OnConfirmed()
  if not pending.live then
    return
  end
  if sent.live then
    Log.Add("buy B01", "a purchase was confirmed while the one before it was not answered: the answer books the later")
  end
  BeginTrace()
  Fill(sent, pending.link, pending.stack, pending.price, 0, pending.seller, pending.id, pending.ends, pending.quality,
    pending.name)
  sent.guildId, sent.guildName, sent.held = pending.guildId, pending.guildName, true
  -- (said awaited inside the confirm itself, where the game says so at once: the stand-in's engine does)
  sent.heard, sent.unsent = heardAt == Clock.Ms(), false
  if not sent.heard then
    TradingHouse.Sent()
  end
  Signal.Emit("purchase sent")
end

local function OnPostPending(bag, slot)
  noted.slot = nil
  local link = slot and slot > 0 and GetItemLink(bag, slot)
  if link and link ~= "" then
    noted.bag, noted.slot, noted.link = bag, slot, link
    noted.quality, noted.name = GetItemDisplayQuality(bag, slot), GetItemName(bag, slot)
  end
end

local function OnPostRequested(bag, slot, quantity, price)
  local link = GetItemLink(bag, slot)
  posting.live, posting.guildId, posting.stack, posting.price = true, (TradingHouse.Open()), quantity, price
  if link ~= "" then
    posting.link, posting.quality, posting.name = link, GetItemDisplayQuality(bag, slot), GetItemName(bag, slot)
  elseif noted.slot == slot and noted.bag == bag then
    posting.link, posting.quality, posting.name = noted.link, noted.quality, noted.name
  else
    posting.link = nil
  end
  noted.slot = nil
end

local function OnCancelRequested(index)
  local link, stack, price, secondsLeft, quality, name = Dealings.OwnListing(index)
  local id = select(9, GetTradingHouseListingItemInfo(index))
  cancelling.live, cancelling.guildId, cancelling.link, cancelling.stack = true, (TradingHouse.Open()), link, stack
  cancelling.price, cancelling.left, cancelling.quality, cancelling.name = price, secondsLeft, quality, name
  cancelling.id = id and id ~= 0 and Key(id) or nil
end

-- Whether the game's list of his listings holds the listing of that id.
local function Holds(id)
  for i = 1, GetNumTradingHouseListings() do
    local other = select(9, GetTradingHouseListingItemInfo(i))
    if other and other ~= 0 and Key(other) == id then
      return true
    end
  end
  return false
end

local function Cancelled()
  if not cancelling.live then
    return
  end
  cancelling.live = false
  if not cancelling.link then
    Log.Add("capture C07", "a cancel went through and the listing sent could not be read: not caught")
  elseif cancelling.id and Holds(cancelling.id) then
    Log.Add("capture C07", "a cancel went through and the listing read as it was sent is still on his list: not caught")
  else
    Signal.Emit("listing cancelled", cancelling.guildId, cancelling.link, cancelling.stack, cancelling.price,
      cancelling.left, cancelling.quality, cancelling.name)
  end
end

Dealings.NO_GOLD, Dealings.GONE, Dealings.OTHER_REFUSAL = "not enough gold", "already gone", "other"

-- The game's answer to a purchase (a TRADING_HOUSE_RESULT_*) in plain words; nothing for SUCCESS.
local function Refusal(result)
  if result == TRADING_HOUSE_RESULT_SUCCESS then
    return nil
  elseif result == TRADING_HOUSE_RESULT_CANT_AFFORD_BUYPRICE then
    return Dealings.NO_GOLD
  elseif result == TRADING_HOUSE_RESULT_ITEM_NOT_FOUND then
    return Dealings.GONE
  end
  return Dealings.OTHER_REFUSAL
end

local function OnResponse(responseType, result)
  if trace.live then
    Note("answer " .. Kind(responseType), result == TRADING_HOUSE_RESULT_SUCCESS and "ok" or tostring(result))
  end
  local ok = result == TRADING_HOUSE_RESULT_SUCCESS
  local guildId = TradingHouse.Open()
  if responseType == TRADING_HOUSE_RESULT_PURCHASE_PENDING then
    if sent.live then
      sent.live = false
      Signal.Emit("purchase answered", ok, sent.guildId, sent.link, sent.stack, sent.price, sent.ends, sent.seller, sent.id,
        sent.quality, sent.name, sent.guildName, Refusal(result))
    else
      Log.Add("buy B01", "a purchase was answered and no listing was known to be pending: not booked")
    end
  elseif responseType == TRADING_HOUSE_RESULT_POST_PENDING then
    if ok and posting.live and posting.link then
      Signal.Emit("listing posted", posting.guildId, posting.link, posting.stack, posting.price, posting.quality, posting.name)
    elseif ok then
      Log.Add("capture C07", "a posting went through and %s: not caught", posting.live and "the item sent could not be read"
        or "no posting was seen sent")
    end
    posting.live = false
  elseif responseType == TRADING_HOUSE_RESULT_CANCEL_SALE_PENDING then
    if ok then
      Cancelled()
      if guildId then
        Signal.Emit("own listings came", guildId, GetNumTradingHouseListings())
      end
    end
    cancelling.live = false
  elseif ok and guildId and responseType == TRADING_HOUSE_RESULT_LISTINGS_PENDING then
    Signal.Emit("own listings came", guildId, GetNumTradingHouseListings())
  end
end

local function OnTimeout(responseType)
  if trace.live then
    Note("gave up", Kind(responseType))
  end
  if responseType == TRADING_HOUSE_RESULT_POST_PENDING then
    posting.live = false
  elseif responseType == TRADING_HOUSE_RESULT_CANCEL_SALE_PENDING then
    cancelling.live = false
  elseif responseType == TRADING_HOUSE_RESULT_PURCHASE_PENDING and sent.live and sent.held then
    sent.held = false
    Signal.Emit("purchase given up", sent.id)
  end
end

-- Places the hooks, once, as the first trader opens (TradingHouse has placed its own then).
local function Attach()
  if attached then
    return
  end
  Events.Hook(_G, "SetPendingItemPurchase", "trader: a purchase pending by slot", OnPendingBySlot)
  Events.Hook(_G, "SetPendingItemPurchaseByItemUniqueId", "trader: a purchase pending by id", OnPendingById)
  Events.Hook(_G, "ClearPendingItemPurchase", "trader: the pending purchase cleared", OnPendingCleared)
  Events.Hook(_G, "ConfirmPendingItemPurchase", "trader: a purchase confirmed", OnConfirmed)
  Events.Hook(_G, "SetPendingItemPost", "trader: an item made pending a post", OnPostPending)
  Events.Hook(_G, "RequestPostItemOnTradingHouse", "trader: a listing posted", OnPostRequested)
  Events.Hook(_G, "CancelTradingHouseListing", "trader: a listing taken down", OnCancelRequested)
  attached = true
end

local function Leave()
  sent.held = false
  pending.live, posting.live, noted.slot = false, false, nil
  cancelling.live = false
end

Signal.On("trader opened", Attach)
Signal.On("trader left", Leave)
Events.On(EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, "trader answer: dealings", OnResponse)
Events.On(EVENT_TRADING_HOUSE_RESPONSE_TIMEOUT, "trader silence: dealings", OnTimeout)
Events.On(EVENT_TRADING_HOUSE_AWAITING_RESPONSE, "trader awaits: dealings", function(responseType)
  if trace.live then
    Note("awaiting", Kind(responseType))
  end
  if responseType == TRADING_HOUSE_RESULT_PURCHASE_PENDING then
    heardAt, sent.heard, sent.held = Clock.Ms(), true, sent.live
    if sent.unsent then
      sent.unsent = false
      Log.Add("buy B01", "the purchase taken as not sent is said awaited after all: the error was another request's")
    end
  end
end)
-- An error before the purchase confirmed was said awaited: the game likely did not send it. The record stays live,
-- so an answer that still comes (the error was another request's) is booked; only the hold on the next is let go.
Events.On(EVENT_TRADING_HOUSE_ERROR, "trader error: dealings", function(code)
  if trace.live then
    Note("error", tostring(code))
  end
  if sent.live and not sent.heard and not sent.unsent then
    sent.unsent, sent.held = true, false
    Log.Add("buy B01", "the purchase confirmed at guild %s is taken as not sent (an error %s, %.0f ms after the confirm, "
      .. "before the game said it awaits the purchase): an answer that still comes is booked", sent.guildId,
      tostring(code), Clock.Ms() - trace.at)
    Signal.Emit("purchase not sent", sent.id, code)
  end
end)

function Dealings.Unsent(id)
  return sent.live and sent.unsent and sent.id == id or false
end
Signal.On("search asked", function(_, _, page)
  if trace.live then
    Note("a search sent, page", tostring(page))
  end
end)

function Dealings.Awaited()
  if not (sent.live and sent.held) then
    return false
  end
  local what, _, lock = TradingHouse.Awaits()
  return what == "a purchase" and lock ~= "given up"
end

function Dealings.Buy(id, price, link, stack, secondsLeft, seller, quality, name)
  if Dealings.Awaited() then
    return false, "unanswered"
  end
  TradingHouse.Yield()
  if not TradingHouse.Free() then
    return false, "busy"
  end
  local id64 = type(id) == "string" and StringToId64(id) or id
  buying.live, buying.link, buying.stack, buying.secondsLeft, buying.seller = true, link, stack, secondsLeft, seller
  buying.quality, buying.name = quality, name
  ClearPendingItemPurchase()
  SetPendingItemPurchaseByItemUniqueId(id64, price)
  buying.live = false
  if not pending.live then
    return false, "not pending"
  end
  BeginTrace(true)
  ConfirmPendingItemPurchase()
  trace.byUs = false
  return true
end

function Dealings.OwnListing(i)
  local _, name, quality, stack, _, secondsLeft, price = GetTradingHouseListingItemInfo(i)
  local link = GetTradingHouseListingItemLink(i)
  if type(link) ~= "string" or link == "" or type(stack) ~= "number" or stack < 1 then
    return nil
  end
  return link, stack, price, secondsLeft, quality, name
end

function Dealings.Keep()
  local _, _, brings = GetTradingHousePostPriceInfo(KEEP_PROBE)
  if type(brings) ~= "number" or brings <= 0 or brings > KEEP_PROBE then
    return nil
  end
  return brings / KEEP_PROBE
end

GM.Dealings = Dealings
