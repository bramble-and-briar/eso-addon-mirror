-- Reads: one read of a trader, from its start to its end, and what it may prove.
--
-- A read adds the listings it shows that were not known, and proves gone the known listings inside what it covered
-- that it did not show: one whose time had run out lapsed, the others went and a going is written with how each
-- went. What a read covers is its scope:
--   whole     ended with the proof that it was whole (Saved.Whole: the last page said no more follow, no page was
--             skipped, the search was unfiltered and never changed), its own pages agreeing (at least one ended,
--             the last saying no more): every listing it knew (a search of one item: that item's)
--   a range   stopped short, with the proof that its pages ran newest first, unbroken, from the first (Saved.Covered;
--             never a search of one item): the store lists by end, latest first, and every listing runs 30 days, so
--             it showed every listing standing that ends after the oldest its own pages showed. Ends are kept to
--             the hour and a listing taken is the known one within an hour (Listings.Match), so the range is the listings
--             ending more than MARGIN_H after that oldest one: those of its hour or the next may stand on the page
--             after. The listings it knew beyond it, or in that margin, stand as they were
-- Any other read adds, and proves nothing gone. A read knows each listing by its place in its own arrays, never by a
-- lookup of its facts, so of two alike (a seller's identical stacks) one shown and one not, the one not shown is
-- the one that went. The player's own listings are no evidence: they are not kept among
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
--   Reads.Take(link, quality, name, stack, price, ends, seller) -> place, item, hour; or false
--                               takes one listing a page shows: the item's link, quality and name, the stack,
--                               the price of the stack, when it ends (seconds), the seller's name. A listing
--                               known (same item and kind, stack, price and seller, its end within an hour:
--                               the nearest first) stayed and writes nothing; any other is added. Returns the
--                               listing's place among what the read knows (a number, one per listing taken, for
--                               the read's life; Reads.Shown), the item its link was resolved to and the hour it
--                               ends (Saved.Hours). False: not kept (no item link, a stack under 1, a price under
--                               0, the player's own: that is handed to facts/Own)
--   Reads.Shown(item, kind, stack, price [, seller, ends]) -> place, hour, sellerName
--                               of the read open, the listing sought among those it took (shown on a page of it)
--                               and still holds as standing: the same listing, else its seller's alike at another
--                               end (Listings.Match, MOVED: a purchase is made of it, and it is the same goods for
--                               the same gold), the nearest end first. Its place (as Reads.Take gave it), the hour
--                               it ends (Saved.Hours) and its seller's name. A seller or an end not given is not
--                               asked for. Nothing where no read is open or it took none such
--   Reads.Page(more)            ends a page: `more` is whether the game said another follows. The page's facts
--                               are written out and its items told
--   Reads.End(now, proof [, weigh, near]) -> whole
--                               ends the taking. Whole, or a range (above): the listings inside its scope not shown
--                               are told apart (below) and Reads.EndStep does the rest (Reads.Ending). Else the read
--                               is kept as a partial one covering nothing and is over. A read not whole, a range or
--                               not, may be opened again (Reads.Again). `weigh(trader) -> 0 to 1` and
--                               `near(traderA, traderB) -> true or false` (trader numbers) are for a going's
--                               last digit (below): with no `weigh` a trader weighs 0.5, with no `near` no
--                               trader is near another
--   Reads.EndStep(deadlineMs) -> finished
--                               a read's end, in steps: each listing inside its scope not shown is taken out of the
--                               standing listings, and where it went its going is written, in one step; then, whole,
--                               the read's line, the trader's counts and items; a range, the trader's count, the
--                               partial read it keeps (covering what it proved: put up at or after the range's
--                               lowest hour), the tally of what it took out (Traders.AddRanged) and one log line.
--                               Saved between two steps, each listing stands or went, once. Emits "read ended"
--                               (guildId, whole, new, went, lapsed, stayed, covered) as the read is over;
--                               covered is true for a range (its tally and span moved), false for any other
--   Reads.Ending() -> true or nothing   whether a read's end is still to be stepped (Reads.EndStep)
--   Reads.Bought(proof, guildId, link, stack, price, ends, seller, now [, weigh, near]) -> true or false
--                               the player bought a listing at `now`: with the proof of the purchase
--                               (Saved.Purchase) it is taken out and a going that was bought is written, its
--                               digit worked out as below. It is never a sale. False: no proof, or no such
--                               listing is held
--   (heard) a sale of another's kept from a guild's own history (Sales.ADDED): the one standing listing at that
--                               guild's trader it ended (Gone.Sold) is taken out and a going written (free, when: the
--                               sale's time; the proof Saved.Sold), as a purchase's is, and it is added to the
--                               trader's tally as gone and sold (Traders.AddRanged), so the next whole read's line
--                               counts it. Nothing where the sale is no
--                               later than the trader's last whole read (that read showed whatever matched it, after it)
--   Reads.Again(guildId, number) -> true or false
--                               opens again, as the same read, the read of that number of that guild's trader,
--                               where it is the read that ended last and ended not whole (a scan stopped, to be taken up): what it took and knew stands, and the
--                               partial read its end kept and the tally it added are let go, so its two goes end as
--                               one read, whole or not. False where it cannot be: another read began since, it was a search of one
--                               item, or an item was folded since (the known set names items by number). His own
--                               listings a read opened again shows are added, never taken as the whole of them
--   Reads.ShownAbove(hour, missed, n, get)
--                               the read open is a scan taken up by its record (capture/TakeUp: its first go's
--                               read was let go): every listing it knows as it begins that ends after `hour` was
--                               shown by that first go, save the n listings get(missed, m) names (m = 1 to n: item,
--                               kind, stack, price, end hour, seller's place), which it did not show. Applied as
--                               the gathering ends. A listing so taken as shown that a page shows again is the same
--                               listing, never a second; none of them is judged at a whole end. His own listings are
--                               not taken as the whole of them (as a read opened again)
--   Reads.Missed(hour, fn [, under]) -> n
--                               of the read open or ended last, the listings known as it began that end after
--                               `hour` (and, given `under`, at or before it: a page asks only for the stretch it
--                               added, so each listing's `how` is worked out once a scan, not once a page) and that
--                               it has not shown: fn(item, kind, stack, price, end hour, seller's
--                               place, how) for each, and how many; `how` is how it went were the read to end now
--                               with it inside its scope, as that end writes it (ReadEnd.Sort): false where it lapsed
--   Reads.Oldest() -> hour      the end (Saved.Hours) of the oldest listing the read's own pages showed; nothing
--                               where none
--   Reads.Reach() -> hour       the hour a range would end at were the read to end now, stopped short with the proof
--                               of its range: what it knew ending after it and did not show, the end takes out
--                               (Reads.Missed(Reads.Reach(), fn) are those); nothing where its pages showed none
--   Reads.Beside(guildId, number) -> true or false
--                               opens again the read Reads.Again would, for one page read beside its own pages (a
--                               page of a search at that trader while its scan can be taken up: capture/TakeUp):
--                               Reads.Take adds what the page shows to what the read took and knew, and moves
--                               nothing of the read's own (its pages, its last page's `more`, its oldest listing,
--                               the partial read its end kept). False where Reads.Again would be
--   Reads.Aside()               ends that page: its facts are written out and told ("read ended", not whole), and
--                               the read is kept as it was, to be opened again; nothing is proved
--   Reads.Kept() -> guildId, number   the read that may be opened again (Reads.Again), or is open for a page beside
--                               its own; nothing where none
--   Reads.Holds(trader) -> true or nothing
--                               whether a read of that trader (its number) is open, from its begin to its end told,
--                               or kept to be opened again. Such a trader is never dropped under it, whoever drops
--                               (facts/Upkeep's sweep asks this): its known set stands on the trader's sellers'
--                               places and listings
--   Reads.Hold(number)          the read of that number, where it is kept, holds every fold (Items.Hold) until it is
--                               opened again, let go or another read begins: its known set names items by number,
--                               and a fold renumbers them (a stopped scan's read, for its take-up: capture/TakeUp)
--   Reads.Let(number)           the read of that number, where it is kept, is let go: it may not be opened again,
--                               and holds no fold
--   Reads.Open() -> guildId, item   the guild id of the read that is open, and the item where it is a search of
--                               one; nothing where none is open
--   Reads.Number()              the number of the read open or ended last among the reads of the UI load
--   Reads.Default(weigh, near)  the `weigh` and `near` a read's end and a purchase use where their caller hands
--                               in none (the traders' table names its own as it loads)
--
-- How a read's end tells apart the listings inside its scope it did not show, and what its line counts: facts/ReadEnd.
--
-- What the read knows is facts/ReadKnown's, shared with its end.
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
local Gone = GM.Gone
local Beside = GM.Beside
local K = GM.ReadKnown
local ReadEnd = GM.ReadEnd

local Reads = {}

local ceil = math.ceil

local UNSEEN, STAYED, NEW, PAIRED, TAKEN, SHOWN_BEFORE, DUE = K.UNSEEN, K.STAYED, K.NEW, K.PAIRED, K.TAKEN,
  K.SHOWN_BEFORE, K.DUE
local SELLERS_MOST = Digits.Most(2)
local RUN_S = 30 * 86400              -- a listing runs 30 days from when it was put up
local one, none = { 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0 }   -- one listing's age band, as Traders.AddRangedBands takes it

local r = K.r
local kItem, kKind, kStack, kPrice, kHour, kSeller, kState = K.item, K.kind, K.stack, K.price, K.hour, K.seller, K.state
local kNext, first, listed, placeOf, toGather, newItems = K.next, K.first, K.listed, K.placeOf, K.toGather, K.newItems
local sellerAt = K.sellerAt
local Know, Like, Empty = K.Know, K.Like, K.Empty
local SAME, MOVED = Listings.SAME, Listings.MOVED

local ShowAbove                 -- (below: a take-up by record's listings shown before)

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
  Traders.AddRanged(r.trader, -r.went, -r.lapsed, -r.likely)   -- (its goes are one read: its end counts them)
  Traders.AddRangedBands(r.trader, K.went, K.lapsed, -1)
  r.open, r.ending, r.kept, r.again, r.holds, r.range = true, false, false, true, false, nil
  return true
end

function Reads.Ending()
  return r.ending or nil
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
  r.me, r.kept, r.again, r.beside, r.holds, r.number = me, false, false, false, false, r.number + 1
  r.above, r.missed, r.missedN, r.missedGet, r.range = nil, nil, 0, nil, nil
  r.known, r.before, r.counted, r.pages, r.more, r.taken, r.oldest = 0, 0, 0, 0, nil, 0, nil
  r.stayed, r.new, r.went, r.lapsed, r.likely, r.pageNew, r.pageSellers, r.newItems = 0, 0, 0, 0, 0, 0, 0, 0
  r.wholeBefore = Traders.Info(trader)
  r.ageFrom = ReadEnd.TallyFrom(trader, now)        -- (the bands' ages are taken as the line's window opens)
  K.Zero(K.counted)
  K.Zero(K.went)
  K.Zero(K.lapsed)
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
        local seller = Sellers.At(place)
        placeOf[seller], sellerAt[place] = place, seller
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
    for i = 1, r.known do
      K.Band(K.counted, i, 1)
    end
    if r.above then
      ShowAbove()
    end
    return true
  end
  return false
end

function Reads.ShownAbove(hour, missed, n, get)
  if r.open then
    r.above, r.missed, r.missedN, r.missedGet, r.again = hour, missed, n, get, true
  end
end

function Reads.Missed(hour, fn, under)
  local n, now = 0, Clock.Seconds()
  for i = 1, r.before do
    if kState[i] == UNSEEN and kHour[i] > hour and (not under or kHour[i] <= under) then
      n = n + 1
      fn(kItem[i], kKind[i], kStack[i], kPrice[i], kHour[i], kSeller[i], ReadEnd.Sort(i, now))
    end
  end
  return n
end

function Reads.Oldest()
  return r.oldest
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
    placeOf[seller], sellerAt[place] = place, seller
  end
  return place or 0
end


-- A take-up by record: the known listings ending after r.above are taken as shown, save those its record names
-- as missed (an item folded since is found under the item it went into).
ShowAbove = function()
  local above = r.above
  r.above = nil
  for i = 1, r.known do
    if kHour[i] > above then
      kState[i] = SHOWN_BEFORE
      r.stayed = r.stayed + 1
    end
  end
  for m = 1, r.missedN do
    local item, kind, stack, price, hour, seller = r.missedGet(r.missed, m)
    local i = Like(SAME, Items.Into(item), kind, stack, price, seller, SHOWN_BEFORE, hour)
    if i then
      kState[i] = UNSEEN
      r.stayed = r.stayed - 1
    end
  end
  r.missed, r.missedGet = nil, nil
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
  if not r.beside and (not r.oldest or hour < r.oldest) then
    r.oldest = hour
  end
  local place = Place(who)
  local known = Like(SAME, item, kind, stack, price, place, UNSEEN, hour)
  if known then
    kState[known] = STAYED
    r.stayed = r.stayed + 1
    return known, item, hour
  end
  known = Like(SAME, item, kind, stack, price, place, SHOWN_BEFORE, hour)
  if known then
    kState[known] = STAYED      -- (shown by the first go of a take-up by record: counted then)
    return known, item, hour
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
  return n, item, hour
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
  local hour = ends and Saved.Hours(ends) or nil
  local best, bestGrade, bestApart = nil, nil, 0
  local i = first[item]
  while i do
    local state = kState[i]
    if state == STAYED or state == NEW then
      local grade, apart = Listings.Match(item, kind, 0, stack, price, hour, place,
        item, kKind[i], 0, kStack[i], kPrice[i], kHour[i], kSeller[i])
      if grade >= MOVED and Listings.Better(grade, apart, bestGrade, bestApart) then
        best, bestGrade, bestApart = i, grade, apart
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


function Reads.Page(more)
  if not r.open or r.ending then
    return
  end
  r.pages = r.pages + 1
  r.more = more and true or false
  ReadEnd.ClosePage()
end


function Reads.End(now, proof, weigh, near)
  if not r.open or r.ending then
    return false
  end
  while not Reads.Gather(nil) do
  end
  return ReadEnd.End(now, proof, weigh or defaultWeigh, near or defaultNear)
end

function Reads.Beside(guildId, number)
  if r.open or not r.kept or r.guildId ~= guildId or r.number ~= number then
    return false
  end
  Own.Look(guildId)
  r.open, r.kept, r.beside = true, false, true
  return true
end

function Reads.Aside()
  if r.open and r.beside then
    ReadEnd.ClosePage()
    r.beside, r.kept = false, true
    ReadEnd.Over(false)
  end
end

function Reads.Kept()
  if r.kept or r.beside then
    return r.guildId, r.number
  end
  return nil
end

function Reads.Holds(trader)
  if (r.open or r.kept) and r.trader == trader then
    return true
  end
  return nil
end

function Reads.Hold(number)
  if r.kept and r.number == number then
    r.holds = true
    Items.Hold(true)
  end
end

function Reads.Let(number)
  if r.kept and r.number == number then
    r.kept, r.holds = false, false
    Items.Hold(false)
  end
end

Reads.EndStep = ReadEnd.Step
Reads.Reach = ReadEnd.Reach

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

-- Takes out listing `at` of the item's (the listings' cursor on it), gone `how` at `when`, known by `now`, and writes
-- its going; the read open or kept at its trader takes it out of what it counts.
local function TakeOut(proof, trader, at, item, how, when, now, weigh, near)
  local kind, _, stack, price, itsEnd, place = Listings.Read(at)
  local hour = Saved.Hours(itsEnd)
  local clear = Gone.Clear(trader, item, kind, price / stack, now, weigh or defaultWeigh, near or defaultNear)
  local band, cheaper = Beside.Of(trader, item, kind, price / stack, now)
  Listings.Remove(at)       -- (Gone.Clear and Beside.Of leave the cursor on the item)
  local window = ceil((when - Gone.Seen(trader, (Traders.Info(trader)), hour, now)) / 3600)
  local seller = place > 0 and place <= Sellers.Open(trader) and Sellers.At(place) or 0
  Goings.Add(proof, item, kind, trader, stack, price, when, how, hour - Saved.Hours(when), window > 1 and window or 1,
    clear, seller, band, cheaper, Saved.IsSale(proof))
  if Saved.IsSale(proof) then
    Traders.Pend(trader, item)      -- (its own verdict waits for the trader's next whole read: facts/ReadEnd)
  end
  Traders.Counted(trader, -1, 0, 0)
  if (r.open or r.kept) and r.trader == trader then
    while not Reads.Gather(nil) do
    end
    -- The open read knows the listing: it is taken out of what the read counts, whatever it had made of it (every
    -- state but UNSEEN, DUE and NEW is counted as stayed: STAYED, SHOWN_BEFORE by ShowAbove, PAIRED by Went).
    local known = Like(SAME, item, kind, stack, price, place, UNSEEN, hour) or Like(SAME, item, kind, stack, price, place, DUE, hour)
      or Like(SAME, item, kind, stack, price, place, STAYED, hour) or Like(SAME, item, kind, stack, price, place, NEW, hour)
      or Like(SAME, item, kind, stack, price, place, SHOWN_BEFORE, hour)
      or Like(SAME, item, kind, stack, price, place, PAIRED, hour)
    if known then
      if kState[known] == NEW then
        r.new = r.new - 1
      else
        r.counted = r.counted - 1
        K.Band(K.counted, known, -1)
        r.stayed = r.stayed - ((kState[known] ~= UNSEEN and kState[known] ~= DUE) and 1 or 0)
      end
      kState[known] = TAKEN
    end
  end
  Saved.Flush()
end

function Reads.Bought(proof, guildId, link, stack, price, ends, seller, now, weigh, near)
  local trader = Saved.IsPurchase(proof) and Traders.Number(guildId)
  local item, kind = Items.Find(link)
  if not trader or not item then
    return false
  end
  local at = Listings.Seek(item, kind, trader, stack, price, Saved.Hours(ends), PlaceAt(trader, seller))
  if not at then
    return false
  end
  TakeOut(proof, trader, at, item, Goings.BOUGHT, now, now, weigh, near)
  return true
end

Signal.On(GM.Sales.ADDED, function(item, guildId, price, time, own, kind, units)
  local trader = not own and Traders.Number(guildId)
  local at = trader and time > (Traders.Info(trader)) and Gone.Sold(trader, item, kind, units, price, time)
  if at then
    local now = Clock.Seconds()
    local from = ReadEnd.TallyFrom(trader, time)
    local band = Traders.AgeBand(from - (select(5, Listings.Read(at)) - RUN_S))
    TakeOut(Saved.Sold(true), trader, at, item, Goings.FREE, time, now)
    -- It went, and sold, in the window of the trader's next whole line, which no longer knows it: the tally that
    -- line adds counts it, as it counts what a stopped scan took out (a read open there has let it go: TakeOut).
    -- Found as the sale was read: the tally's span reaches to now.
    Traders.AddRanged(trader, 1, 0, 1, from, now > time and now or time)
    one[band] = 1
    Traders.AddRangedBands(trader, one, none, 1)
    one[band] = 0
  end
end)

GM.Reads = Reads
