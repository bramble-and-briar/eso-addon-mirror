-- Handoff: from a listing the add-on knows to the same listing on the trader's own pages. Three steps any flow
-- may list by name to find a listing at the trader that is open (the flow "buy" lists them, whether a row's Buy or
-- the Buy List's round starts it). Its interface is the steps' names: its module holds nothing.
--
-- Its context holds what is sought and where to go on a miss:
--   context.seek = { item, kind, guildId, stack, price, ends, seller, alike, cheaper, gone, read }
--                         the item and kind (facts/Items), the trader's guild, the stack, the price of the whole
--                         stack, when it ends (seconds) and the seller's name, each nil where it is not asked for.
--                         Whether a listing of the page is the one sought is Listings.Match's to say: the same one,
--                         else its seller's alike at another end (MOVED: the same goods for the same gold); alike
--                         true: where the page shows all of the item's listings (its verdict would be "gone" or "not
--                         read") and none of them is that, another seller's alike will do (ALIKE; the
--                         Buy List's round: the name the page gives a seller is not proven the name a scan kept);
--                         of several of a grade the one that ends nearest the end sought;
--                         cheaper true: there, with none alike either, the cheapest of the item's kind and stack
--                         priced under it will do (CHEAPER; the Buy List's round: a seller who took the listing down and put
--                         it up again for less, export 160: four stations at 93K found gone, their seller's at 90K
--                         bought by hand right after, console.log 128638-128773);
--                         gone: by the game's id of a listing, true where it refused a purchase of it as already
--                         gone: the page in hand shows it still (the game builds its results anew after a purchase
--                         made alone, tradinghouse_browseresults_gamepad.lua:240-244), and it is passed over;
--                         read: the identity of a search (TradingHouse.Search) whose page came and was read since the
--                         listing was sought first: that page in hand says "gone" as the flow's own search does
--   context.seek of a flow that looks for no one listing (the Short List's round) names what "handoff: search" sends,
--   beside guildId: link (an item's, the facts may not know it) or search (a saved one: the game's table of it),
--   cheapest (the cheapest for one first), page (that page of the search in hand, in place of a new search)
--   context.missed        the name of the borrowing flow's step to go to when the trader could not be searched
--   "handoff: look on the page"    looks for the listing on the page the trader's results hold now. Found:
--                         context.listing = { id, price, link, stack, secondsLeft, seller, quality, name }, as
--                         capture's step "purchase: send" takes it, and context.verdict nil; context.by "seller"
--                         (the seller's name sought), "alike" (no seller sought, or seek.alike's listing) or
--                         "cheaper" (seek.cheaper's listing). Not found:
--                         context.listing nil, and context.verdict what the page says of it (below) unless a
--                         step before already gave one. context.others: how many other listings of the item the
--                         page holds. It asks the game nothing and always goes on to the next step
--   "handoff: wait for the trader" waits until the trader takes a search at once (no answer awaited, no
--                         cooldown), looking every WAIT_MS, FREE_MS at most; then the next step. Else
--                         context.verdict = "busy" and the flow goes to context.missed
--   "handoff: search"     sends the game's own search of the item (capture's Search.Item, which stops a scan
--                         under way: context.scanStopped is then true), the category the game fills for it
--                         taken off (TradingHouse.SearchItem: a wrong one found nothing), and waits for its
--                         page, ANSWER_MS at most
--                         from its handing, then for capture's read of that page to be over (its "search read"
--                         or "search not read", READ_MS at most: context.read says whether it was read), which goes
--                         ahead of the other work meanwhile (Work.Await), or no longer than its coming where
--                         capture took it up in no read (the page before it was still being taken); then the
--                         next step (context.searched is true). Else context.verdict = "refused", "no answer",
--                         "given up" (the search was cancelled before it was sent: the player's Back on the
--                         results), "withdrawn", or "not sent" (the game ended it unsent, or still held it unsent
--                         SEND_MS after it was handed: then it is taken back), and
--                         the flow goes to context.missed. So whatever the game does with it, the search is over
--                         within ANSWER_MS and READ_MS, and a flow that searched goes on with no read of its page
--                         still being written
-- The verdicts of a page that does not hold the listing: "not on this page" (the search has more pages, or another than
-- its first is in hand), "ranged" (a range set at the trader that the item's search leaves standing may hide it), "gone" (the item's own search showed all of it, and
-- capture read that page: it writes what went, from the same page), "not read" (the item's own search showed all
-- of it, but capture did not read that page: nothing can be said gone), "not shown" (the page is of another
-- search, or no page is in hand: another search was begun since it came, his or another add-on's, which empties the
-- list).
--
-- Signals, for the trail: "listing found" (the listing sought is on the page in hand: "handoff: look on the
-- page"), "trader busy" ("handoff: wait for the trader" found it not yet free: an answer awaited or its cooldown)
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Flow = GM.Flow
local Work = GM.Work
local TradingHouse = GM.TradingHouse
local Saved = GM.Saved
local Items = GM.Items
local Listings = GM.Listings
local Scan = GM.Scan
local Search = GM.Search

local Handoff = {}

local WAIT_MS = 100
local FREE_MS = 15000
local ANSWER_MS = 20000         -- from the search handed to the game to its page (or the game's word that none comes)
local READ_MS = 10000           -- a page's read is a few frames' work; past this it is taken as not read
-- The trader was free and its cooldown over as the search was handed ("handoff: wait for the trader"), so the game
-- sends it at once but for its own match of the item's name, a lookup on the console itself
-- (tradinghouse_shared.lua:529-530, 553); a whole search came back in under a second on his console (console.log
-- 75389, 75437). One the game still holds unsent past this never went out (export 186, console.log 75467-75555).
local SEND_MS = 3000
-- A saved search's words are no exact name: the game's match of them may be over many items' names before it sends. Not
-- measured on the console.
local SAVED_SEND_MS = 8000

Signal.Declare("listing found")
Signal.Declare("trader busy")

-- What the page on show says of a listing it does not hold: gone only on the page of the item's own search that
-- came and was read (context.read, or the search its starter says was: seek.read).
local function PageVerdict(context)
  local search, kind, plain, page, more = TradingHouse.Search()
  if kind ~= TradingHouse.ITEM or not TradingHouse.Held() or Items.Find(TradingHouse.Item() or "") ~= context.seek.item then
    return "not shown"
  elseif more or page > 0 then
    return "not on this page"
  elseif not plain then
    return "ranged"
  elseif not context.read and context.seek.read ~= search then
    return "not read"
  end
  return "gone"
end

-- Of the page's listings: the slot and grade of the one nearest what is sought (ALIKE at the least), the slot of the
-- cheapest that is CHEAPER, and how many are of the item.
local function Look(seek)
  local trader, now = TradingHouse.Open(), Clock.Seconds()
  local hour = seek.ends and Saved.Hours(seek.ends) or nil
  local best, bestGrade, bestApart = nil, nil, 0
  local cheaper, least, count = nil, seek.price, 0
  for slot = 1, TradingHouse.Slots() do
    local link, stack, price, _, _, seller, secondsLeft, id = TradingHouse.Listing(slot)
    local item, kind = nil, nil
    if link and not (seek.gone and seek.gone[id]) then
      item, kind = Items.Find(link)
    end
    if item == seek.item then
      count = count + 1
      local grade, apart = Listings.Match(seek.item, seek.kind, seek.guildId, seek.stack, seek.price, hour, seek.seller,
        item, kind, trader, stack, price, Saved.Hours(now + secondsLeft), seller)
      if grade >= Listings.ALIKE and Listings.Better(grade, apart, bestGrade, bestApart) then
        best, bestGrade, bestApart = slot, grade, apart
      elseif grade == Listings.CHEAPER and price < least then
        cheaper, least = slot, price
      end
    end
  end
  return best, bestGrade, cheaper, count
end

Flow.Step("handoff: look on the page", function(flow, context)
  local seek = context.seek
  local best, grade, cheaper, count = Look(seek)
  local found = best and grade >= Listings.MOVED and best or nil
  context.listing, context.others = nil, count - (found and 1 or 0)
  context.by = found and (seek.seller and "seller" or "alike") or nil
  local alike = seek.alike and best or nil
  local instead = alike or (seek.cheaper and cheaper) or nil
  if not found and instead then
    local verdict = PageVerdict(context)
    if verdict == "gone" or verdict == "not read" then
      found, context.by = instead, alike and "alike" or "cheaper"
    end
  end
  if found then
    local link, stack, price, quality, name, seller, secondsLeft, id = TradingHouse.Listing(found)
    context.listing = { id = id, price = price, link = link, stack = stack, secondsLeft = secondsLeft, seller = seller,
      quality = quality, name = name }
    context.verdict = nil
    Signal.Emit("listing found")
  else
    context.verdict = context.verdict or PageVerdict(context)
  end
  return Flow.NEXT
end)

Flow.Step("handoff: wait for the trader", function(flow, context, signal)
  if signal == nil then
    context.waitUntil = Clock.Ms() + FREE_MS
  end
  if TradingHouse.Open() ~= context.seek.guildId then
    context.verdict = "left"
    return Flow.To(context.missed)
  elseif TradingHouse.Free() and TradingHouse.Cooldown() <= 0 then
    return Flow.NEXT
  elseif Clock.Ms() >= context.waitUntil then
    context.verdict = "busy"
    return Flow.To(context.missed)
  elseif signal == nil then
    Signal.Emit("trader busy")
  end
  return Flow.Wait(WAIT_MS)
end)

-- The verdict the flow goes on with, where the search did not come.
local function Missed(context, verdict)
  context.verdict = verdict
  return Flow.To(context.missed)
end

local function Kind(seek)
  return seek.search and TradingHouse.SAVED or TradingHouse.ITEM
end

-- Hands the game the search, or the page, the seek names.
local function Send(seek, link)
  if seek.page then
    return TradingHouse.AskPage(seek.page)
  elseif seek.search then
    return Search.Saved(seek.search)
  end
  return Search.Item(link, seek.cheapest)
end

local WAITS = { "search asked", "page came", "search failed" }

Flow.Step("handoff: search", function(flow, context, signal, first, why, ...)
  local now = Clock.Ms()
  if signal == nil then
    local seek = context.seek
    context.scanStopped = context.scanStopped or Scan.Running() ~= nil
    context.verdict, context.came, context.read = nil, nil, false
    context.link = not seek.search and (seek.link or Items.Link(seek.item, seek.kind)) or nil
    if not Send(seek, context.link) then
      context.verdict = "refused"
      return Flow.To(context.missed)
    end
    context.searched, context.searchSent, context.handedAt = true, false, now
    return Flow.Wait(seek.search and SAVED_SEND_MS or SEND_MS, WAITS[1], WAITS[2], WAITS[3])
  end
  if context.came then
    -- (its page came: the next step waits for capture's read of it to be over, READ_MS from its coming)
    context.read = signal == "search read" and select(5, ...) == context.came
    if context.read or (signal == "search not read" and first == context.came) or now >= context.readBy then
      Flow.Give(flow, context.awaits)
      return Flow.NEXT
    end
    return Flow.Wait(context.readBy - now, "search read", "search not read")
  end
  local search, kind, _, page = TradingHouse.Search()
  local asked = Kind(context.seek)
  if signal == "page came" and kind == asked and TradingHouse.Item() == context.link and page == (context.seek.page or 0) then
    local reading = Search.Reading(search)
    if not reading then
      return Flow.NEXT          -- (capture, which heard the page first, reads it not)
    end
    context.came, context.readBy = search, now + READ_MS
    Work.Await(reading)
    context.awaits = Flow.Took(flow, Work.Release, reading)
    return Flow.Wait(READ_MS, "search read", "search not read")
  elseif signal == "search failed" then
    return Missed(context, why == "timed out" and "no answer" or why)
  elseif signal == "search asked" and why == asked then
    context.searchSent = true
  elseif signal == Flow.TIMEOUT and not context.searchSent then
    -- (held unsent past SEND_MS: taken back, so that it never goes out after the flow has gone on)
    TradingHouse.Withdraw(asked)
    return Missed(context, "not sent")
  elseif now >= context.handedAt + ANSWER_MS then
    return Missed(context, "no answer")
  elseif signal == Flow.TIMEOUT then
    return Flow.Wait(context.handedAt + ANSWER_MS - now, WAITS[1], WAITS[2], WAITS[3])
  end
  return Flow.Wait(ANSWER_MS, WAITS[1], WAITS[2], WAITS[3])    -- (woken by a signal: the wait in hand goes on)
end)

GM.Handoff = Handoff
