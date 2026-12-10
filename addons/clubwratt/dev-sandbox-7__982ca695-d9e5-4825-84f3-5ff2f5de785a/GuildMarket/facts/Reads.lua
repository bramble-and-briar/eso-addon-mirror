-- Reads: one read of a trader, from its start to its end, and what it may prove.
--
-- A read adds the listings it shows that were not known. Only a read ended with the proof that it was whole
-- (Saved.Whole: the last page said no more follow, no page was skipped, the search was unfiltered and never
-- changed), whose own pages agree (at least one ended, the last saying no more), closes out the known listings
-- it did not show: one whose time had run out lapsed, the others went and a going is written with how each went.
-- A partial read adds, and proves nothing gone. The player's own listings are no evidence: they are not kept among
-- the standing listings, and each the read shows is handed to the store of his own (facts/Own: Own.Look as the read
-- begins, Own.Shown, Own.Looked as it is over, whole where it is whole and no search of one item). A listing is his
-- where its seller's name is his account name by Text.SameAccount, told from the names as the game gives them.
--
--   Reads.Begin(guildId, guildName, now, me [, item]) -> true or false
--                               begins a read of the guild's trader at `now` (false: a read is open). `me` is
--                               the player's account name as the game gives it. With `item`, the read is a search of that one item:
--                               it knows and proves that item's listings only. Ends a fold under way and holds
--                               the others until the read's end. It reads none of the trader's sellers or items
--   Reads.Gather(deadlineMs) -> finished
--                               in steps to the deadline: the trader's seller places, the items it lists (a text
--                               of its list a step), then the known set (the trader's listings of those items);
--                               a listing taken before it has ended ends it first
--   Reads.Take(link, quality, name, stack, price, ends, seller) -> place, or false
--                               takes one listing a page shows: the item's link, quality and name, the stack,
--                               the price of the stack, when it ends (seconds), the seller's name. A listing
--                               known (same item and kind, stack, price and seller, its end within an hour:
--                               the nearest first) stayed and writes nothing; any other is added. Returns the
--                               listing's place among what the read knows (a number, one per listing taken, for
--                               the read's life; Reads.Shown). False: not kept (no item link, a stack under 1, a
--                               price under 0, the player's own: that is handed to facts/Own)
--   Reads.Shown(item, kind, stack, price [, seller, ends]) -> place, hour, sellerName
--                               of the read open, a listing it took (shown on a page of it) and still holds as
--                               standing, of that item, kind, stack and price (and seller's name, where given):
--                               its place (as Reads.Take gave it), the hour it ends (Saved.Hours) and its
--                               seller's name; the one ending nearest `ends` where several are. Nothing where
--                               no read is open or it took none such
--   Reads.Page(more)            ends a page: `more` is whether the game said another follows. The page's facts
--                               are written out and its items told
--   Reads.End(now, proof [, weigh, near, newest]) -> whole
--                               ends the taking. Not whole: the read is kept as a partial one (covering every
--                               listing put up since its oldest where `newest` says the pages ran newest first,
--                               unbroken, from the first) and is over. Whole: the listings not shown are told
--                               apart (below) and Reads.EndStep does the rest. `weigh(trader) -> 0 to 1` and
--                               `near(traderA, traderB) -> true or false` (trader numbers) are for a going's
--                               last digit (below): with no `weigh` a trader weighs 0.5, with no `near` no
--                               trader is near another
--   Reads.EndStep(deadlineMs) -> finished
--                               a whole read's end, in steps: each listing not shown is taken out of the
--                               standing listings, and where it went its going is written, in one step; then
--                               the read's line, the trader's counts and items. Saved between two steps, each
--                               listing stands or went, once. Emits "read ended" (guildId, whole, new, went,
--                               lapsed, stayed) as the read is over
--   Reads.Bought(proof, guildId, link, stack, price, ends, seller, now [, weigh, near]) -> true or false
--                               the player bought a listing at `now`: with the proof of the purchase
--                               (Saved.Purchase) it is taken out and a going that was bought is written, its
--                               digit worked out as below. It is never a sale. False: no proof, or no such
--                               listing is held
--   Reads.Again(guildId, number) -> true or false
--                               opens again, as the same read, the read of that number of that guild's trader,
--                               where it is the read that ended last and ended not whole (a scan stopped, to be taken up): what it took and knew stands, and the
--                               partial read its end kept is let go, so its two goes end as one read, whole or
--                               not. False where it cannot be: another read began since, it was a search of one
--                               item, or an item was folded since (the known set names items by number). His own
--                               listings a read opened again shows are added, never taken as the whole of them
--   Reads.Open() -> guildId, item   the guild id of the read that is open, and the item where it is a search of
--                               one; nothing where none is open
--   Reads.Number()              the number of the read open or ended last among the reads of the UI load
--   Reads.Default(weigh, near)  the `weigh` and `near` a read's end and a purchase use where their caller hands
--                               in none (the traders' table names its own as it loads)
--
-- How a whole read tells the listings it did not show, by the old add-on's comparison (rule digest 2.3):
--   lapsed    its end is no later than an hour after the read: taken out, counted, no going
--   stayed    where 20 or more of them have a like among the read's new listings (same but for the end) and
--             those outnumber the listings that stayed, the ends are not gone by: each such pair is one listing
--   went      every other: a going with how it went (Goings.FREE; UNDERCUT where a listing of its kind that stayed
--             asked less for one; RELISTED where its seller has a new listing of the kind; BOTH; plus SEARCH in
--             a search), the hours it had left, its window (hours since the trader's last whole read, or since
--             the later partial read that covered it) and its last digit
-- A going's last digit, 0 to 9, is round(9 / (1 + C)): C sums, over the listings of its item and kind that stand
-- at other traders as it goes and ask less for one, w x (its price for one - theirs) / its price for one, where
-- w is 1 for a trader near its own and else what `weigh` says of that trader. No cheaper copy elsewhere gives 9.
-- The read's line counts against the known set at its start: before (with those upkeep shed), stayed, went,
-- lapsed, new, and likely sold (went with neither a cheaper one staying nor a relisting).
--
-- Nothing of a read is saved but what it writes through the other files of facts.
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Digits = GM.Digits
local Saved = GM.Saved
local Text = GM.Text
local Listings = GM.Listings
local Goings = GM.Goings
local Sellers = GM.Sellers
local Traders = GM.Traders
local Items = GM.Items
local Own = GM.Own

local Reads = {}

local floor, ceil = math.floor, math.ceil

local UNSEEN, STAYED, NEW, PAIRED, TAKEN, LAPSED = 0, 1, 2, 3, 4, 5
local TIMES_OFF_MIN = 20
local RUN_S = 30 * 86400              -- a listing runs 30 days from when it was put up
local SELLERS_MOST = Digits.Most(2)

Signal.Declare("read ended")

-- The read that is open: `r` holds its plain values, the arrays below what it knows. r.before is how many
-- listings were known as it began (they are the first of the arrays), r.counted how many of those its line counts.
local r = { open = false, kept = false, number = 0 }     -- kept: ended not whole, it may be opened again (Reads.Again)
-- The known set: for each listing its item, kind, stack, price, end (hours), seller's place and state; `first`
-- gives an item's first listing here and kNext the next of the same item.
local kItem, kKind, kStack, kPrice, kHour, kSeller, kState, kNext = {}, {}, {}, {}, {}, {}, {}, {}
local first, listed, placeOf = {}, {}, {}     -- by item; items in the trader's list; a seller's place by its number
local toGather, newItems = {}, {}

local function Empty(t)
  for k in pairs(t) do
    t[k] = nil
  end
end

local function Know(item, kind, stack, price, hour, seller, state)
  local n = r.known + 1
  r.known = n
  kItem[n], kKind[n], kStack[n], kPrice[n], kHour[n], kSeller[n], kState[n] = item, kind, stack, price, hour, seller, state
  kNext[n] = first[item]
  first[item] = n
  return n
end

function Reads.Open()
  if r.open then
    return r.guildId, r.scope
  end
  return nil
end

function Reads.Number()
  return r.number
end

-- Reads.Began() -> trader, began    the trader number of the read open and when it began; 0, 0 where none is open
function Reads.Began()
  return r.open and r.trader or 0, r.open and r.began or 0
end

function Reads.Again(guildId, number)
  if not r.open then
    Items.FinishFold()      -- (a fold it ends is one since: below)
  end
  if r.open or not r.kept or r.guildId ~= guildId or r.number ~= number then
    return false
  end
  Items.Hold(true)
  Own.Look(guildId)
  Traders.DropPartial(r.trader, r.now)
  r.open, r.ending, r.kept, r.again = true, false, false, true
  return true
end

Signal.On("item folded", function()
  r.kept = false
end)

local defaultWeigh, defaultNear = nil, nil

function Reads.Default(weigh, near)
  defaultWeigh, defaultNear = weigh, near
end

function Reads.Begin(guildId, guildName, now, me, item)
  local trader = not r.open and Traders.Resolve(guildId, guildName)
  if not trader then
    return false
  end
  Items.FinishFold()
  Items.Hold(true)
  Empty(first)
  Empty(listed)
  Empty(placeOf)
  r.open, r.ending, r.guildId, r.trader, r.scope, r.began = true, false, guildId, trader, item, now
  r.me, r.kept, r.again, r.number = me, false, false, r.number + 1
  r.known, r.before, r.counted, r.pages, r.more, r.taken, r.oldest = 0, 0, 0, 0, nil, 0, nil
  r.stayed, r.new, r.went, r.lapsed, r.likely, r.pageNew, r.pageSellers, r.newItems = 0, 0, 0, 0, 0, 0, 0, 0
  r.wholeBefore = Traders.Info(trader)
  r.places = Sellers.Open(trader)
  Own.Look(guildId)
  r.fill, r.placeAt = r.places, 1             -- the seller places to read into placeOf, and the next
  toGather[1] = item
  r.toGather, r.text, r.gatherAt = item and 1 or 0, not item and 1 or nil, 1
  return true
end

-- Whether the gathering is over: every seller place read, every text of the trader's list, every item gathered.
local function Gathered()
  return r.placeAt > r.fill and not r.text and r.gatherAt > r.toGather
end

function Reads.Gather(deadlineMs)
  if not r.open or Gathered() then
    return true
  end
  local trader = r.trader
  if r.placeAt <= r.fill then
    Sellers.Open(trader)
  end
  repeat
    if r.placeAt <= r.fill then
      for place = r.placeAt, math.min(r.fill, r.placeAt + 15) do
        placeOf[Sellers.At(place)] = place
        r.placeAt = place + 1
      end
    elseif r.text then
      local n = Traders.ItemsOf(trader, r.text, toGather, r.toGather)
      r.text, r.toGather = n and r.text + 1, n or r.toGather
    end
    for _ = r.gatherAt, r.text and 0 or math.min(r.toGather, r.gatherAt + 15) do
      local item = toGather[r.gatherAt]
      r.gatherAt = r.gatherAt + 1
      if not listed[item] then
        listed[item] = true
        for i = 1, Listings.Open(item) do
          local kind, at, stack, price, ends, seller = Listings.Read(i)
          if at == trader then
            Know(item, kind, stack, price, Saved.Hours(ends), seller, UNSEEN)
          end
        end
      end
    end
  until Gathered() or not deadlineMs or Clock.Ms() >= deadlineMs
  if Gathered() then
    r.before, r.counted = r.known, r.known
    return true
  end
  return false
end

-- The seller's place at the trader, given a new one where the trader has not had the seller; 0 for none.
local function Place(seller)
  if seller == 0 then
    return 0
  end
  local place = placeOf[seller]
  if not place and r.places < SELLERS_MOST then
    Sellers.Append(r.trader, seller)
    r.places = r.places + 1
    r.pageSellers = r.pageSellers + 1
    place = r.places
    placeOf[seller] = place
  end
  return place or 0
end

-- The known listing of those facts in state `state` whose end is nearest `hour` and within `slack` hours of it.
local function Like(item, kind, stack, price, seller, state, hour, slack)
  local best, bestApart = nil, slack + 1
  local i = first[item]
  while i do
    if kState[i] == state and kKind[i] == kind and kStack[i] == stack and kPrice[i] == price and kSeller[i] == seller then
      local apart = kHour[i] - hour
      if apart < 0 then
        apart = -apart
      end
      if apart < bestApart then
        best, bestApart = i, apart
      end
    end
    i = kNext[i]
  end
  return best
end

function Reads.Take(link, quality, name, stack, price, ends, seller)
  if not r.open or r.ending then
    return false
  end
  while not Reads.Gather(nil) do
  end
  local item, kind = Items.Resolve(link, quality, name)
  if not item or (r.scope and item ~= r.scope) or type(stack) ~= "number" or stack < 1 or type(price) ~= "number"
      or price < 0 then
    return false
  end
  if Text.SameAccount(seller, r.me) then
    Own.Shown(item, kind, stack, price, ends)
    return false
  end
  local who = Sellers.Number(seller)
  local hour = Saved.Hours(ends)
  r.taken = r.taken + 1
  if not r.oldest or hour < r.oldest then
    r.oldest = hour
  end
  local place = Place(who)
  local known = Like(item, kind, stack, price, place, UNSEEN, hour, 1)
  if known then
    kState[known] = STAYED
    r.stayed = r.stayed + 1
    return known
  end
  if not Listings.Add(item, kind, r.trader, stack, price, ends, place) then
    return false
  end
  local n = Know(item, kind, stack, price, hour, place, NEW)
  r.new, r.pageNew = r.new + 1, r.pageNew + 1
  if not listed[item] then
    listed[item] = true
    r.newItems = r.newItems + 1
    newItems[r.newItems] = item
  end
  return n
end

function Reads.Shown(item, kind, stack, price, seller, ends)
  if not r.open or r.ending then
    return nil
  end
  local who = seller and Sellers.Find(seller)
  local place = who and placeOf[who]
  if seller and not place then
    return nil
  end
  local hour = ends and Saved.Hours(ends)
  local best, bestApart = nil, nil
  local i = first[item]
  while i do
    local state = kState[i]
    if (state == STAYED or state == NEW) and kKind[i] == kind and kStack[i] == stack and kPrice[i] == price
        and (not place or kSeller[i] == place) then
      local apart = hour and math.abs(kHour[i] - hour) or 0
      if not best or apart < bestApart then
        best, bestApart = i, apart
      end
    end
    i = kNext[i]
  end
  if not best then
    return nil
  end
  local at = kSeller[best]
  local name = nil
  if at > 0 and at <= Sellers.Open(r.trader) then
    name = Sellers.Name(Sellers.At(at))
  end
  return best, kHour[best], name
end

-- Writes out what the listings taken since the last page changed.
local function ClosePage()
  local trader = r.trader
  if r.newItems > 0 then
    Traders.AddItems(trader, newItems, r.newItems)
  end
  Traders.Counted(trader, r.pageNew, r.newItems, r.pageSellers)
  r.pageNew, r.newItems, r.pageSellers = 0, 0, 0
  Saved.Flush()
end

function Reads.Page(more)
  if not r.open or r.ending then
    return
  end
  r.pages = r.pages + 1
  r.more = more and true or false
  ClosePage()
end

-- The read is over.
local function Over(whole)
  Saved.Flush()
  Items.Hold(false)
  r.open, r.ending = false, false
  Own.Looked(whole and not r.scope and not r.again, r.now)
  Signal.Emit("read ended", r.guildId, whole, r.new, r.went, r.lapsed, r.stayed)
end

function Reads.End(now, proof, weigh, near, newest)
  if not r.open or r.ending then
    return false
  end
  while not Reads.Gather(nil) do
  end
  ClosePage()
  r.now = now
  if not (Saved.IsWhole(proof) and r.pages > 0 and r.more == false) then
    local since = newest and r.oldest and Saved.OfHours(r.oldest) - RUN_S or 0
    Traders.AddPartial(r.trader, now, since, r.taken)
    Over(false)
    r.kept = not r.scope
    return false
  end
  r.ending, r.proof, r.now, r.weigh, r.near, r.endAt = true, proof, now, weigh or defaultWeigh, near or defaultNear, 1
  local hour = Saved.Hours(now)
  local apart = 0
  for i = 1, r.before do
    if kState[i] == UNSEEN then
      if kHour[i] <= hour + 1 then
        kState[i] = LAPSED
      elseif Like(kItem[i], kKind[i], kStack[i], kPrice[i], kSeller[i], NEW, kHour[i], Digits.Most(3)) then
        apart = apart + 1
      end
    end
  end
  r.timesOff = apart >= TIMES_OFF_MIN and apart > r.stayed
  return true
end

-- Takes a known listing out of the standing listings. Returns whether it was still there.
local function Out(i)
  local at = Listings.Seek(kItem[i], kKind[i], r.trader, kStack[i], kPrice[i], kHour[i], kSeller[i])
  if at then
    Listings.Remove(at)
  end
  return at ~= nil
end

-- When a listing of a trader that ends at `hour` was last seen: the trader's last whole read (`whole`), or a later
-- partial read that covered it.
local function LastSeen(trader, whole, hour, now)
  local seen = whole
  local putUp = Saved.OfHours(hour) - RUN_S
  local partials = Traders.Partials(trader)
  for p = 1, partials do
    local at, since = Traders.Partial(trader, p)
    if since > 0 and putUp >= since and at + 59 > seen then
      seen = at + 59      -- (a partial read's time is kept to its minute)
    end
  end
  if seen == 0 then
    seen = partials > 0 and Traders.Partial(trader, partials) or now - 3600
  end
  return seen
end

-- A going's last digit: how clear a listing of `trader` asking `each` for one is, at `now`, of cheaper copies of
-- its item and kind standing at other traders.
local function Clear(trader, item, kind, each, now, weigh, near)
  local cheaper = 0
  for j = 1, Listings.Open(item) do
    local itsKind, at, stack, price, ends = Listings.Read(j)
    if itsKind == kind and at ~= trader and ends >= now and price / stack < each then
      local weight = 1
      if not (near and near(at, trader)) then
        weight = weigh and weigh(at) or 0.5
        if type(weight) ~= "number" or weight < 0 then
          weight = 0
        end
      end
      cheaper = cheaper + weight * (each - price / stack) / each
    end
  end
  return floor(9 / (1 + cheaper) + 0.5)
end

-- Known listing i was not shown and had time left: it is one of a pair where the ends are off, or it went.
local function Went(i)
  local item, kind, stack, price, seller = kItem[i], kKind[i], kStack[i], kPrice[i], kSeller[i]
  local like = Like(item, kind, stack, price, seller, NEW, kHour[i], Digits.Most(3))
  if r.timesOff and like then
    kState[like], kState[i] = PAIRED, TAKEN
    r.stayed, r.new = r.stayed + 1, r.new - 1
    Out(i)
    return
  end
  local each, cheaper, relisted = price / stack, false, false
  local j = first[item]
  while j do
    if kKind[j] == kind then
      local state = kState[j]
      cheaper = cheaper or ((state == STAYED or state == PAIRED) and kPrice[j] / kStack[j] < each)
      relisted = relisted or (state == NEW and seller > 0 and kSeller[j] == seller)
    end
    j = kNext[j]
  end
  kState[i] = TAKEN
  local clear = Clear(r.trader, item, kind, each, r.now, r.weigh, r.near)   -- (read before the listing is taken out)
  Out(i)
  local how = Goings.FREE + (cheaper and 1 or 0) + (relisted and 2 or 0) + (r.scope and Goings.SEARCH or 0)
  local window = ceil((r.now - LastSeen(r.trader, r.wholeBefore, kHour[i], r.now)) / 3600)
  Goings.Add(r.proof, item, kind, r.trader, stack, price, r.now, how, kHour[i] - Saved.Hours(r.now),
    window > 1 and window or 1, clear)
  r.went = r.went + 1
  if not cheaper and not relisted then
    r.likely = r.likely + 1
  end
end

-- A whole read's last step: its line, and the trader's counts, items and time. A search of one item leaves a
-- sighting instead: it is no read of the trader.
local function Close()
  local trader, proof, now = r.trader, r.proof, r.now
  local standing, lowest = 0, nil
  for i = 1, r.known do
    local state = kState[i]
    if state == STAYED or state == NEW or state == PAIRED then
      standing = standing + 1
      toGather[standing] = kItem[i]
      local each = kPrice[i] / kStack[i]
      lowest = (not lowest or each < lowest) and each or lowest
    end
  end
  local _, _, listings, items, _, shed = Traders.Info(trader)
  if r.scope then
    Traders.Counted(trader, -(r.went + r.lapsed), 0, 0)
    if lowest then
      Traders.Sighted(trader, r.scope, now, lowest)
    end
    return
  end
  local partials = Traders.Partials(trader)
  local since = r.wholeBefore > 0 and r.wholeBefore or (partials > 0 and Traders.Partial(trader, partials) or 0)
  if since > 0 then
    local window = ceil((now - since) / 3600)
    local flags = (partials > 0 or r.wholeBefore == 0) and Traders.OLD_PARTIAL or 0
    Traders.AddLine(proof, trader, now, window > 1 and window or 1, r.counted + shed, r.stayed, r.went, r.lapsed + shed,
      r.new, flags + (r.timesOff and Traders.TIMES_OFF or 0), r.likely)
  end
  local _, different = Traders.SetItems(proof, trader, toGather, standing)
  Traders.Counted(trader, standing - listings, different - items, 0)
  Traders.Whole(proof, trader, now)
end

function Reads.EndStep(deadlineMs)
  if not r.ending then
    return true
  end
  repeat
    for _ = 1, 4 do
      local i = r.endAt
      if i > r.before then
        Close()
        Over(true)
        return true
      end
      r.endAt = i + 1
      if kState[i] == LAPSED then
        kState[i] = TAKEN
        if Out(i) then
          r.lapsed = r.lapsed + 1
        else
          r.counted = r.counted - 1   -- (upkeep shed it meanwhile and counted it for the trader)
        end
      elseif kState[i] == UNSEEN then
        Went(i)
      end
    end
    Saved.Flush()
  until not deadlineMs or Clock.Ms() >= deadlineMs
  return false
end

-- The place of a seller's name among a trader's sellers; nothing where the name is not among them.
local function PlaceAt(trader, name)
  local seller = Sellers.Find(type(name) == "string" and name or "")
  for place = 1, seller and Sellers.Open(trader) or 0 do
    if Sellers.At(place) == seller then
      return place
    end
  end
  return nil
end

function Reads.Bought(proof, guildId, link, stack, price, ends, seller, now, weigh, near)
  local trader = Saved.IsPurchase(proof) and Traders.Number(guildId)
  local item, kind = Items.Find(link)
  if not trader or not item then
    return false
  end
  local hour = Saved.Hours(ends)
  local at = Listings.Seek(item, kind, trader, stack, price, hour, PlaceAt(trader, seller))
  if not at then
    return false
  end
  local _, _, _, _, itsEnd, place = Listings.Read(at)
  hour = Saved.Hours(itsEnd)
  -- (Clear leaves the cursor on the item)
  local clear = Clear(trader, item, kind, price / stack, now, weigh or defaultWeigh, near or defaultNear)
  Listings.Remove(at)
  local window = ceil((now - LastSeen(trader, (Traders.Info(trader)), hour, now)) / 3600)
  Goings.Add(proof, item, kind, trader, stack, price, now, Goings.BOUGHT, hour - Saved.Hours(now),
    window > 1 and window or 1, clear)
  Traders.Counted(trader, -1, 0, 0)
  if (r.open or r.kept) and r.trader == trader then
    while not Reads.Gather(nil) do
    end
    -- The open read knows the listing: it is taken out of what the read counts, whatever it had made of it.
    local known = Like(item, kind, stack, price, place, UNSEEN, hour, 1)
      or Like(item, kind, stack, price, place, STAYED, hour, 1) or Like(item, kind, stack, price, place, NEW, hour, 1)
    if known then
      if kState[known] == NEW then
        r.new = r.new - 1
      else
        r.counted = r.counted - 1
        r.stayed = r.stayed - (kState[known] == STAYED and 1 or 0)
      end
      kState[known] = TAKEN
    end
  end
  Saved.Flush()
  return true
end

GM.Reads = Reads
