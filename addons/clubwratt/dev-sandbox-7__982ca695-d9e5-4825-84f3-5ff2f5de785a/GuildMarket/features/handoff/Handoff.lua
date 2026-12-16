-- Handoff: from a listing the add-on knows to the same listing on the trader's own pages. Three steps any flow
-- may list by name to find a listing at the trader that is open (the flow "buy" lists them, whether a row's Buy or
-- the Buy List's round starts it). Its interface is the steps' names: its module holds nothing.
--
-- Its context holds what is sought and where to go on a miss:
--   context.seek = { item, kind, guildId, stack, price, seller, alike }
--                         the item and kind (facts/Items), the trader's guild, the stack, the price of the whole
--                         stack, and the seller's name where one is to be matched (nil: any seller's); alike true:
--                         where the page shows all of the item's listings (its verdict would be "gone" or "not
--                         read") and none of them is that seller's, the first alike to it in the rest will do (the
--                         Buy List's round: the name the page gives a seller is not proven the name a scan kept)
--   context.missed        the name of the borrowing flow's step to go to when the trader could not be searched
--   "handoff: look on the page"    looks for the listing on the page the trader's results hold now. Found:
--                         context.listing = { id, price, link, stack, secondsLeft, seller, quality, name }, as
--                         capture's step "purchase: send" takes it, and context.verdict nil; context.by "seller"
--                         (the seller's name sought) or "alike" (no seller sought, or seek.alike's listing). Found
--                         or not, but for one found by the seller's name, context.sellers: the sellers' names, as
--                         the page gives them, of the page's listings alike to it that were not taken, SELLERS_MOST
--                         at most, ", " between ("" for none). Not found:
--                         context.listing nil, and context.verdict what the page says of it (below) unless a
--                         step before already gave one. context.others: how many other listings of the item the
--                         page holds. It asks the game nothing and always goes on to the next step
--   "handoff: wait for the trader" waits until the trader takes a search at once (no answer awaited, no
--                         cooldown), looking every WAIT_MS, FREE_MS at most; then the next step. Else
--                         context.verdict = "busy" and the flow goes to context.missed
--   "handoff: search"     sends the game's own search of the item (capture's Search.Item, which stops a scan
--                         under way: context.scanStopped is then true), the category the game fills for it
--                         taken off (TradingHouse.SearchItem: a wrong one found nothing; where the listing is
--                         then found, one "trader:" line names the category the game had filled), and waits for its page, ANSWER_MS at most
--                         from its handing, then for capture's read of that page to be over (its "search read"
--                         or "search not read", READ_MS at most: context.read says whether it was read); then the
--                         next step (context.searched is true). Else context.verdict = "refused", "no answer",
--                         "given up" (the search was cancelled before it was sent: the player's Back on the
--                         results), "withdrawn", or "not sent" (the game ended it unsent, or still held it unsent
--                         SEND_MS after it was handed: then it is taken back), one "trader:" line says why, and
--                         the flow goes to context.missed. So whatever the game does with it, the search is over
--                         within ANSWER_MS and READ_MS, and a flow that searched goes on with no read of its page
--                         still being written
-- The verdicts of a page that does not hold the listing: "not on this page" (the search has more pages), "ranged"
-- (a price or level range set at the trader may hide it), "gone" (the item's own search showed all of it, and
-- capture read that page: it writes what went, from the same page), "not read" (the item's own search showed all
-- of it, but capture did not read that page: nothing can be said gone), "not shown" (the page is of another
-- search).
--
-- Signals, for the trail: "listing found" (the listing sought is on the page in hand: "handoff: look on the
-- page"), "trader busy" ("handoff: wait for the trader" found it not yet free: an answer awaited or its cooldown)
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Flow = GM.Flow
local TradingHouse = GM.TradingHouse
local Items = GM.Items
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
local SELLERS_MOST = 5          -- the most names context.sellers holds: enough to see a name's form beside the one kept

local names = {}                -- context.sellers in the making: the page's sellers of the alike listings

Signal.Declare("listing found")
Signal.Declare("trader busy")

-- What the page on show says of a listing it does not hold: gone only on the page of the item's own search that
-- came and was read (context.read).
local function PageVerdict(context)
  local _, kind, plain, _, more = TradingHouse.Search()
  if kind ~= TradingHouse.ITEM or Items.Find(TradingHouse.Item() or "") ~= context.seek.item then
    return "not shown"
  elseif more then
    return "not on this page"
  elseif not plain then
    return "ranged"
  elseif not context.read then
    return "not read"
  end
  return "gone"
end

-- A seller's name of an alike listing, kept for context.sellers once.
local function Seen(seller)
  for i = 1, #names do
    if names[i] == seller then
      return
    end
  end
  if #names < SELLERS_MOST then
    names[#names + 1] = tostring(seller)
  end
end

Flow.Step("handoff: look on the page", function(flow, context)
  local seek = context.seek
  local found, alike, others = nil, nil, 0
  for i = #names, 1, -1 do
    names[i] = nil
  end
  for slot = 1, TradingHouse.Slots() do
    local link, stack, price, _, _, seller = TradingHouse.Listing(slot)
    local item, kind = nil, nil
    if link then
      item, kind = Items.Find(link)
    end
    if item == seek.item then
      local same = kind == seek.kind and stack == seek.stack and price == seek.price
      if not found and same and (seek.seller == nil or seek.seller == seller) then
        found = slot
      else
        others = others + 1
        alike = alike or (same and slot) or nil
        if same then
          Seen(seller)
        end
      end
    end
  end
  context.listing, context.others = nil, others
  context.by = found and (seek.seller and "seller" or "alike") or nil
  if not found and seek.alike and alike then
    local verdict = PageVerdict(context)
    if verdict == "gone" or verdict == "not read" then
      found, context.by = alike, "alike"
    end
  end
  context.sellers = context.by ~= "seller" and table.concat(names, ", ") or nil
  if found then
    local link, stack, price, quality, name, seller, secondsLeft, id = TradingHouse.Listing(found)
    context.listing = { id = id, price = price, link = link, stack = stack, secondsLeft = secondsLeft, seller = seller,
      quality = quality, name = name }
    context.verdict = nil
    if context.filled then
      Log.Add("trader T10", "the search of %s found it with the category taken off: the game had filled %s",
        Items.Name(seek.item) or "an item", context.filled)
      context.filled = nil
    end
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

-- Why the search did not come, in the log's words; the verdict the flow goes on with.
local WHY = { ["not sent"] = "the game ended it unsent", ["no answer"] = "no answer", refused = "the game refused it",
  ["given up"] = "the game gave it up", withdrawn = "taken back for a purchase of his" }

local function Missed(context, verdict, words, how)
  context.verdict = verdict
  Log.Add("trader T10", "the search of %s did not come: %s%s, %.1f s after it was handed to the game",
    Items.Name(context.seek.item) or "an item", how or WHY[verdict] or verdict, words and (" (" .. words .. ")") or "",
    (Clock.Ms() - context.handedAt) / 1000)
  return Flow.To(context.missed)
end

local WAITS = { "search asked", "page came", "search failed" }

Flow.Step("handoff: search", function(flow, context, signal, first, why, ...)
  local now = Clock.Ms()
  if signal == nil then
    local seek = context.seek
    context.scanStopped = context.scanStopped or Scan.Running() ~= nil
    context.verdict, context.link, context.came, context.read = nil, Items.Link(seek.item, seek.kind), nil, false
    local handed, filled = Search.Item(context.link)
    if not handed then
      context.verdict = "refused"
      return Flow.To(context.missed)
    end
    context.filled = filled
    context.searched, context.searchSent, context.handedAt = true, false, now
    return Flow.Wait(SEND_MS, WAITS[1], WAITS[2], WAITS[3])
  end
  if context.came then
    -- (its page came: the next step waits for capture's read of it to be over, READ_MS from its coming)
    if signal == "search read" and select(5, ...) == context.came then
      context.read = true
      return Flow.NEXT
    elseif (signal == "search not read" and first == context.came) or now >= context.readBy then
      return Flow.NEXT
    end
    return Flow.Wait(context.readBy - now, "search read", "search not read")
  end
  local search, kind = TradingHouse.Search()
  if signal == "page came" and kind == TradingHouse.ITEM and TradingHouse.Item() == context.link then
    context.came, context.readBy = search, now + READ_MS
    return Flow.Wait(READ_MS, "search read", "search not read")
  elseif signal == "search failed" then
    local words = select(1, ...)
    return Missed(context, why == "timed out" and "no answer" or why, why == "timed out" and "the game's own time-out" or words)
  elseif signal == "search asked" and why == TradingHouse.ITEM then
    context.searchSent = true
  elseif signal == Flow.TIMEOUT and not context.searchSent then
    -- (held unsent past SEND_MS: taken back, so that it never goes out after the flow has gone on)
    TradingHouse.Withdraw(TradingHouse.ITEM)
    return Missed(context, "not sent", "its match of the item's name not over: taken back", "the game held it unsent")
  elseif now >= context.handedAt + ANSWER_MS then
    return Missed(context, "no answer", nil)
  elseif signal == Flow.TIMEOUT then
    return Flow.Wait(context.handedAt + ANSWER_MS - now, WAITS[1], WAITS[2], WAITS[3])
  end
  return Flow.Wait(ANSWER_MS, WAITS[1], WAITS[2], WAITS[3])    -- (woken by a signal: the wait in hand goes on)
end)

GM.Handoff = Handoff
