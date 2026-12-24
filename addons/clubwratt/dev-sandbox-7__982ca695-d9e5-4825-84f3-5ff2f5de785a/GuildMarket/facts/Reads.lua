-- Reads: one read of a trader, from its start to its end, and what it may prove.
--
-- A read adds the listings it shows that were not known, and proves gone the known listings inside what it covered
-- that it did not show: one whose time had run out lapsed, the others went and a going is written with how each
-- went. What a read covers is its scope:
--   whole     ended with the proof that it was whole (Saved.Whole: the last page said no more follow, no page was
--             skipped, the search was unfiltered and never changed), its own pages agreeing (at least one ended,
--             the last saying no more): every listing it knew (a search of one item: that item's)
--   a range   stopped short, with pages proven read in order (Saved.Covered, and the one value below; never a search
--             of one item): the store lists by end, latest first, and every listing runs 30 days, so
--             it showed every listing standing that ends after the last one on its proven pages. Ends are kept to
--             the hour and a listing taken is the known one within an hour (Listings.Match), so the range is the listings
--             ending more than MARGIN_H after that last one: those of its hour or the next may stand on the page
--             after. The listings it knew beyond it, or in that margin, stand as they were
-- Any other read adds, and proves nothing gone. A read knows each listing by its place in its own arrays, never by a
-- lookup of its facts, so of two alike (a seller's identical stacks) one shown and one not, the one not shown is
-- the one that went. The player's own listings are no evidence: they are not kept among
-- the standing listings, and each the read shows is handed to the store of his own (facts/Own: Own.Look as the read
-- begins, Own.Shown, Own.Looked as it is over, whole where it is whole and no search of one item). A listing is his
-- where its seller's name is his account name by Text.SameAccount, told from the names as the game gives them.
--
-- THE ONE VALUE: how much of the trader, from its first listing, is proven read in order. It has two halves, since the
-- pages' numbers move while what was shown stays shown, and an end:
--   r.depth   so many listings from the first, as the pages are numbered now, stand on pages read in order: which page
--             is asked next, and whether a page that comes follows them (Reads.Joins)
--   r.hour    the end (Saved.Hours) of the last listing on the pages proven: every listing that ends later was shown. It
--             is all a range may reach to, what a stopped scan's record says and what the bar shows. false: none can be told
--   r.all     the last of those pages said that no more follow: the whole trader was shown
-- Prove is the one function that moves it, on these events and no other:
--   a read begins               nothing proven; by a record (Reads.ShownAbove) every listing above that go's hour
--   taken up again              (Reads.Again) the numbers are of another moment: depth 0. What was shown stays shown
--   a page that joins           (Reads.Page with its number) to that page's end, where it reaches further. Whether it joins
--                               is known as it comes: its number follows, or it overlaps what was shown (capture/TakeUp)
--   he bought                   (Reads.Slid) every page after the listing begins one listing later: depth less one. Not
--                               for one that ends below r.hour, which stood deeper, nor once the whole trader was shown
--   the store lists otherwise   (Reads.Unordered) not by end, latest first: numbers prove a whole trader still, no range
-- A page that joins nothing, a page turned to, a scan that goes back, a page asked again, a stop, his own search and a page
-- read beside move nothing. So an event forgotten takes out too little, which the next read puts right; the one that must
-- never be forgotten is his purchase, or a listing of his own he takes down (capture/Scan's Moved is their one door).
--
--   Reads.Begin(guildId, guildName, now, me [, item]) -> true or false
--                               begins a read of the guild's trader at `now` (false: a read is open). `me` is
--                               the player's account name as the game gives it. With `item`, the read is a search of that one item:
--                               it knows and proves that item's listings only. Ends a fold under way and holds
--                               the others until the read's end. It reads none of the trader's sellers or items
--   Reads.Gather(deadlineMs) -> finished
--                               in steps to the deadline: the trader's seller places, then, a text of its list of items
--                               at a time, the known set (the trader's listings of those items);
--                               a listing taken before it has ended ends it first
--   Reads.Take(link, quality, name, stack, price, ends, seller) -> place, item, hour, added; or false
--                               takes one listing a page shows: the item's link, quality and name, the stack,
--                               the price of the stack, when it ends (seconds), the seller's name. A listing
--                               known (same item and kind, stack, price and seller, its end within an hour:
--                               the nearest first) stayed and writes nothing; any other is added. Returns the
--                               listing's place among what the read knows (a number, one per listing taken, for
--                               the read's life; Reads.Shown), the item its link was resolved to and the hour it
--                               ends (Saved.Hours); added: true where it was not known. False: not kept (no item link, a stack under 1, a price under
--                               0, the player's own: that is handed to facts/Own)
--   Reads.Shown(item, kind, stack, price [, seller, ends]) -> place, hour, sellerName
--                               of the read open, the listing sought among those it took (shown on a page of it)
--                               and still holds as standing: the same listing, else its seller's alike at another
--                               end (Listings.Match, MOVED: a purchase is made of it, and it is the same goods for
--                               the same gold), the nearest end first. Its place (as Reads.Take gave it), the hour
--                               it ends (Saved.Hours) and its seller's name. A seller or an end not given is not
--                               asked for. Nothing where no read is open or it took none such
--   Reads.Page(more [, page])   ends a page: `more` is whether the game said another follows; `page` its number at the
--                               trader (the first 0) where it joins the pages proven, nothing where it does not or no
--                               one asks: it proves nothing then. The page's facts are written out and its items told
--   Reads.Joins(page) -> true or false    whether a page of that number follows the pages proven
--   Reads.Slid([ends])          he bought a listing at the trader, or may have, or took down one of his, that ends then (nothing: not known, or
--                               known to have stood on a page proven)
--   Reads.Unordered()           the store lists in another order than by end, latest first
--   Reads.Proven() -> pages, hour, all   how many pages are proven, so the number of the one to read next; the end
--                               (Saved.Hours) of the last listing on pages proven, nothing where none can be told; whether they
--                               are the whole trader. Of the read open or ended last
--   Reads.Passed(ends)          the page in hand shows a listing the read took off another page, that ends then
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
--   Reads.Bought(proof, guildId, link, stack, price, ends, seller, now [, weigh, near, shown]) -> true or false
--                               the player bought a listing at `now`: with the proof of the purchase
--                               (Saved.Purchase) it is taken out and a going that was bought is written, its
--                               digit worked out as below. It is never a sale. `shown`: its place in the read open or
--                               kept (Reads.Take's), where that read showed it: of its seller's alike it is that one.
--                               False: no proof, or no such listing is held
--   (heard) a sale of another's kept from a guild's own history (Sales.ADDED): the one standing listing at that
--                               guild's trader it ended (Gone.Sold) is taken out and a going written (free, when: the
--                               sale's time; the proof Saved.Sold), as a purchase's is, and it is added to the
--                               trader's tally as gone and sold (Traders.AddRanged), so the next whole read's line
--                               counts it. Nothing where a read has found that listing gone already (Gone.Told), nor
--                               where the sale is no
--                               later than the trader's last whole read (that read showed whatever matched it, after it).
--                               Of a sale from before the read open began, a listing that read has shown is not the one
--   Reads.Again(guildId, number) -> true or false
--                               opens again, as the same read, the read of that number of that guild's trader,
--                               where it is the read that ended last and ended not whole (a scan stopped, to be taken up): what it took and knew stands. The
--                               partial read its end kept and the tally it added stand in the saved tree until its end puts
--                               its own in their place, so its two goes end as one read, whole or not, and a UI that goes
--                               before that loses nothing. False where it cannot be: another read began since, it was a search of one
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
--   Reads.Reach() -> hour       the hour a range would end at were the read to end now, stopped short: what it knew
--                               ending after it and did not show, the end takes out
--                               (Reads.Missed(Reads.Reach(), fn) are those); nothing where no page is proven
--   Reads.Beside(guildId, number) -> true or false
--                               opens again the read Reads.Again would, for one page read beside its own pages (a
--                               page of a search at that trader while its scan can be taken up: capture/TakeUp):
--                               Reads.Take adds what the page shows to what the read took and knew, and moves
--                               nothing of the read's own (its pages, its last page's `more`, what is proven, the
--                               partial read its end kept). False where Reads.Again would be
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

local floor, ceil = math.floor, math.ceil

local UNSEEN, STAYED, NEW, PAIRED, TAKEN, SHOWN_BEFORE, DUE = K.UNSEEN, K.STAYED, K.NEW, K.PAIRED, K.TAKEN,
  K.SHOWN_BEFORE, K.DUE
local SELLERS_MOST = Digits.Most(2)
local PAGE_SLOTS = 100                  -- the listings of a full page
local BEGUN, RECORD, AGAIN, PAGE, SLID, UNORDERED = 1, 2, 3, 4, 5, 6      -- what moves the one value (above)

local r = K.r
local placeOf, sellerAt, toGather, newItems = K.placeOf, K.sellerAt, K.toGather, K.newItems
local Know, Like, State, Be = K.Know, K.Like, K.State, K.Be
local SAME, MOVED = Listings.SAME, Listings.MOVED

local ShowAbove                 -- (below: a take-up by record's listings shown before)

local function Prove(event, given)
  if event == BEGUN then
    r.depth, r.hour, r.all = 0, nil, false
  elseif event == RECORD then
    r.hour = given
  elseif event == AGAIN then
    r.depth, r.all = 0, false
  elseif event == UNORDERED then
    r.hour = false
  elseif event == SLID then
    if r.depth > 0 and not r.all and not (given and r.hour and Saved.Hours(given) < r.hour) then
      r.depth = r.depth - 1
    end
  elseif event == PAGE and (given + 1) * PAGE_SLOTS > r.depth then
    r.depth, r.all = (given + 1) * PAGE_SLOTS, not r.more
    if r.hour ~= false and r.low and not (r.hour and r.hour <= r.low) then
      r.hour = r.low
    end
  end
end

function Reads.Proven()
  return floor(r.depth / PAGE_SLOTS), r.hour or nil, r.all
end

function Reads.Joins(page)
  return page * PAGE_SLOTS <= r.depth
end

function Reads.Slid(ends)
  Prove(SLID, ends)
end

function Reads.Unordered()
  Prove(UNORDERED)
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
  Traders.Aside(r.trader)
  r.open, r.ending, r.kept, r.again, r.holds, r.range, r.came, r.low = true, false, false, true, false, nil, false, nil
  Prove(AGAIN)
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
  K.Begin()
  K.Empty(placeOf)
  r.open, r.ending, r.guildId, r.trader, r.scope, r.began = true, false, guildId, trader, item, now
  r.me, r.kept, r.again, r.beside, r.holds, r.number = me, false, false, false, false, r.number + 1
  r.above, r.missed, r.missedN, r.missedGet, r.range, r.partialAt = nil, nil, 0, nil, nil, nil
  r.before, r.counted, r.pages, r.more, r.taken, r.came, r.low = 0, 0, 0, nil, 0, false, nil
  Prove(BEGUN)
  r.wentKept, r.lapsedKept, r.likelyKept = 0, 0, 0
  r.stayed, r.new, r.went, r.lapsed, r.likely, r.pageNew, r.pageSellers, r.newItems = 0, 0, 0, 0, 0, 0, 0, 0
  r.wholeBefore = Traders.Info(trader)
  r.places = Sellers.Open(trader)
  r.met = not item and select(2, Traders.Info(trader)) == 0 and select(5, Traders.Info(trader)) == 0 and r.places > 0 and {} or nil
  Own.Look(guildId)
  r.fill, r.placeAt = r.places, 1             -- the seller places to read into placeOf, and the next
  toGather[1] = item or 0
  r.toGather, r.text, r.gatherAt = item and 1 or 0, not item and 1 or nil, 1     -- (the text of its list to read next)
  return true
end

-- Whether the gathering is over: every seller place read, every text of the trader's list, every item gathered.
local function Gathered()
  return r.placeAt > r.fill and not r.text and r.gatherAt > r.toGather
end

-- Whether the trader's list of items holds the item.
local listed = {}

local function InList(trader, item)
  local text = 1
  local n = Traders.ItemsOf(trader, text, listed, 0)
  while n do
    for i = 1, n do
      if listed[i] == item then
        return true
      end
    end
    text = text + 1
    n = Traders.ItemsOf(trader, text, listed, 0)
  end
  return false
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
    elseif r.gatherAt > r.toGather then
      local n = Traders.ItemsOf(trader, r.text, toGather, 0)
      r.text, r.toGather, r.gatherAt = n and r.text + 1, n or 0, 1
    end
    for _ = r.gatherAt, math.min(r.toGather, r.gatherAt + 15) do
      local item = toGather[r.gatherAt]
      r.gatherAt = r.gatherAt + 1
      -- (a search of an item the trader's list lacks: the first listing of it taken puts it on, Take)
      if r.scope and not InList(trader, item) or K.List(item) then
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
    Prove(RECORD, hour - ReadEnd.MARGIN_H)
  end
end

function Reads.Missed(hour, fn, under)
  local n, now = 0, Clock.Seconds()
  for i = 1, r.before do
    local state, ends = State(i)
    if state == UNSEEN and ends > hour and (not under or ends <= under) then
      n = n + 1
      local item, kind, stack, price, seller = K.Of(i)
      fn(item, kind, stack, price, ends, seller, ReadEnd.Sort(i, now))
    end
  end
  return n
end

-- The seller's place at the trader, given a new one where the trader has not had the seller; 0 for none.
local function Place(seller)
  if seller == 0 then
    return 0
  end
  local place = placeOf[seller]
  if place and r.met and place <= r.fill and not r.met[place] then
    r.met[place] = true               -- (a trader forgotten keeps its sellers' places, and counts none of them: Begin)
    r.pageSellers = r.pageSellers + 1
  end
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
    if select(2, State(i)) > above then
      Be(i, SHOWN_BEFORE)
      r.stayed = r.stayed + 1
    end
  end
  for m = 1, r.missedN do
    local item, kind, stack, price, hour, seller = r.missedGet(r.missed, m)
    local i = Like(SAME, Items.Into(item), kind, stack, price, seller, SHOWN_BEFORE, hour)
    if i then
      Be(i, UNSEEN)
      r.stayed = r.stayed - 1
    end
  end
  r.missed, r.missedGet = nil, nil
end

-- (r.low: the end of the oldest listing the page in hand shows, of those the read keeps)
function Reads.Passed(ends)
  local hour = Saved.Hours(ends)
  if not r.low or hour < r.low then
    r.low = hour
  end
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
  Reads.Passed(ends)
  local place = Place(who)
  -- (a take-up by record: of a seller's two alike, one shown by the first go and one it missed, the one shown again is the
  -- first; the other stays to be missed)
  local known = Like(SAME, item, kind, stack, price, place, SHOWN_BEFORE, hour)
  if known then
    Be(known, STAYED)           -- (shown by the first go of a take-up by record: counted then)
    return known, item, hour
  end
  known = Like(SAME, item, kind, stack, price, place, UNSEEN, hour)
  if known then
    Be(known, STAYED)
    r.stayed = r.stayed + 1
    return known, item, hour
  end
  if not Listings.Add(item, kind, r.trader, stack, price, ends, place) then
    return false
  end
  local n = Know(item, kind, stack, price, hour, place, NEW)
  r.new, r.pageNew = r.new + 1, r.pageNew + 1
  if K.List(item) then
    r.newItems = r.newItems + 1
    newItems[r.newItems] = item
  end
  return n, item, hour, true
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
  local i = K.First(item)
  while i do
    local state, itsHour = State(i)
    if state == STAYED or state == NEW then
      local _, itsKind, itsStack, itsPrice, itsSeller = K.Of(i)
      local grade, apart = Listings.Match(item, kind, 0, stack, price, hour, place,
        item, itsKind, 0, itsStack, itsPrice, itsHour, itsSeller)
      if grade >= MOVED and Listings.Better(grade, apart, bestGrade, bestApart) then
        best, bestGrade, bestApart = i, grade, apart
      end
    end
    i = K.Next(i, item)
  end
  if not best then
    return nil
  end
  local at = select(5, K.Of(best))
  local name = nil
  if at > 0 and at <= Sellers.Open(r.trader) then
    name = Sellers.Name(Sellers.At(at))
  end
  return best, select(2, State(best)), name
end


function Reads.Page(more, page)
  if not r.open or r.ending then
    return
  end
  r.pages, r.came, r.more = r.pages + 1, true, more and true or false
  if page then
    Prove(PAGE, page)
  end
  r.low = nil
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

-- Whether known listing i is that listing (Listings.SAME) and still counted.
local function Alike(i, item, kind, stack, price, place, hour)
  if i < 1 or i > r.known or State(i) == TAKEN then
    return false
  end
  local itsItem, itsKind, itsStack, itsPrice, itsSeller = K.Of(i)
  return (Listings.Match(item, kind, 0, stack, price, hour, place, itsItem, itsKind, 0, itsStack, itsPrice,
    select(2, State(i)), itsSeller)) >= SAME
end

-- Takes out listing `at` of the item's (the listings' cursor on it), gone `how` at `when`, known by `now`, and writes
-- its going; the read open or kept at its trader takes it out of what it counts.
local function TakeOut(proof, trader, at, item, how, when, now, weigh, near, shown)
  local kind, _, stack, price, itsEnd, place = Listings.Read(at)
  local hour = Saved.Hours(itsEnd)
  local clear = Gone.Clear(trader, item, kind, price / stack, now,
    (Gone.Weights(trader, weigh or defaultWeigh, near or defaultNear)))
  local band, cheaper = Beside.Of(trader, item, kind, price / stack, now)
  Listings.Remove(at)       -- (Gone.Clear and Beside.Of read the item once between them, and leave the cursor on it)
  local window = ceil((when - Gone.Seen(trader, (Traders.Info(trader)), hour, now)) / 3600)
  local seller = place > 0 and place <= Sellers.Open(trader) and Sellers.At(place) or 0
  Goings.Add(proof, item, kind, trader, stack, price, when, how, hour - Saved.Hours(when), window > 1 and window or 1,
    clear, seller, band, cheaper, Saved.IsSale(proof))
  Traders.Counted(trader, -1, 0, 0)
  if (r.open or r.kept) and r.trader == trader then
    -- (A read still gathering is left to: an item is gathered whole in one piece, so of an item it has not come to it knows
    -- nothing, finds nothing here, and gathers what stands without this one. No wait for it: a large trader's is 200 ms.)
    -- The open read knows the listing: it is taken out of what the read counts, whatever it had made of it (every
    -- state but UNSEEN, DUE and NEW is counted as stayed: STAYED, SHOWN_BEFORE by ShowAbove, PAIRED by Went).
    -- Of two alike the one he bought off a page of the read (`shown`, its place in it) is the one gone, and the other is
    -- still to be shown or missed; where the read showed neither, or cannot say, one it has not shown is taken.
    local known = shown and Alike(shown, item, kind, stack, price, place, hour) and shown
      or Like(SAME, item, kind, stack, price, place, UNSEEN, hour) or Like(SAME, item, kind, stack, price, place, DUE, hour)
      or Like(SAME, item, kind, stack, price, place, STAYED, hour) or Like(SAME, item, kind, stack, price, place, NEW, hour)
      or Like(SAME, item, kind, stack, price, place, SHOWN_BEFORE, hour)
      or Like(SAME, item, kind, stack, price, place, PAIRED, hour)
    if known then
      local was = State(known)
      if was == NEW then
        r.new = r.new - 1
      else
        r.counted = r.counted - 1
        r.stayed = r.stayed - ((was ~= UNSEEN and was ~= DUE) and 1 or 0)
      end
      Be(known, TAKEN)
    end
  end
  Saved.Flush()
end

function Reads.Bought(proof, guildId, link, stack, price, ends, seller, now, weigh, near, shown)
  local trader = Saved.IsPurchase(proof) and Traders.Number(guildId)
  local item, kind = Items.Find(link)
  if item and Items.Sort(item) == Items.FOLDED then
    item, kind = Items.Resolve(link)      -- (met with no name first: this read, which holds the folds, keeps its listing under its name)
  end
  if not trader or not item then
    return false
  end
  local place = PlaceAt(trader, seller)
  if not place and type(seller) == "string" and seller ~= "" then
    return false                    -- (a seller the trader was never read to have: another's alike listing is not his)
  end
  local at = Listings.Seek(item, kind, trader, stack, price, Saved.Hours(ends), place)
  if not at then
    return false
  end
  TakeOut(proof, trader, at, item, Goings.BOUGHT, now, now, weigh, near, shown)
  return true
end

-- The listing (the cursor on its item) that a sale of the trader's guild ended (Gone.Sold). Of a sale from before the read
-- open there began, one that read has shown stood after it: the one sold is sought among those it knows and has not shown.
-- (A read still gathering has shown none yet.)
local function Ended(trader, item, kind, units, price, time)
  if not r.open or r.trader ~= trader or r.scope and r.scope ~= item or time > r.began or not Gathered() then
    return Gone.Sold(trader, item, kind, units, price, time)
  end
  local found, count = nil, 0
  local i = K.First(item)
  while i do
    local state, hour = State(i)
    local _, itsKind, stack, itsPrice = K.Of(i)
    if (state == UNSEEN or state == DUE or state == SHOWN_BEFORE or state == K.LAPSED) and itsKind == kind and stack == units
        and itsPrice == price and Gone.Could(trader, Saved.OfHours(hour), time) then
      found, count = i, count + 1
    end
    i = K.Next(i, item)
  end
  if count ~= 1 then
    return nil
  end
  return Listings.Seek(item, kind, trader, units, price, select(2, State(found)), (select(5, K.Of(found))))
end

Signal.On(GM.Sales.ADDED, function(item, guildId, price, time, own, kind, units)
  local trader = not own and Traders.Number(guildId)
  local at = trader and time > (Traders.Info(trader)) and Ended(trader, item, kind, units, price, time)
  if at and not Gone.Told(trader, item, kind, units, price, time) then
    local now = Clock.Seconds()
    local from = ReadEnd.TallyFrom(trader, time)
    TakeOut(Saved.Sold(true), trader, at, item, Goings.FREE, time, now)
    -- It went, and sold, in the window of the trader's next whole line, which no longer knows it: the tally that
    -- line adds counts it, as it counts what a stopped scan took out (a read open there has let it go: TakeOut).
    -- Found as the sale was read: the tally's span reaches to now.
    Traders.AddRanged(trader, 1, 0, 1, from, now > time and now or time)
  end
end)

GM.Reads = Reads
