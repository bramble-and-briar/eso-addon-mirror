-- Matching: the player's records (his purchases, his sales, the listings he put up) folded into the things he
-- traded, an item at a time. A thing is what one row of the Trades page's "all" stands for: a purchase and what
-- became of it; or a listing of something he never bought here, with its relists and its sale; or a sale nothing
-- else accounts for. The rule, for one item, its records in the order of what they hold (the minute, then purchase,
-- listing, sale, then the price, units, guild, kind; never the order they were read in, so a sale read hours late
-- gives the same things as one read at once):
--   a listing   covers his purchases of the item (in any guild: a flip is bought at one trader and listed at
--               another) made before it was put up, with units not yet sold: first the latest whose units left
--               are exactly its units (a stack bought and listed whole), else the latest first, up to its units.
--               It takes nothing (a listing taken down gives its units back). A listing's put time known only from
--               its end (a list's or a scan's: its end less 30 days, the end kept to the hour) may read up to the
--               margin `matchS` before the posting itself, so for such a listing "before" is its time plus that
--               margin; one caught as he posted it has its own minute. It joins the thing of the first it covers.
--               One no purchase covers takes its units from his earlier listings of the item that are off the
--               market unsold and have units not yet up again (goods taken down and put up again, at another
--               price, another trader or in other stacks): first the latest with exactly its units left, else
--               the latest first, up to its units. It joins the thing of the first it took from; one that took
--               none is a thing of its own
--   a sale      ends the listing of the same guild, units and price it falls within the 30 days of: the earliest
--               that is off his list now, and one on his list only where no other is (a list not read since the
--               sale: of two alike listings the one still on his list is the one that did not sell);
--               it takes units first from the purchases that listing covered (the units listed are the units
--               sold), then from his purchases made by that listing's time (with its margin; with no listing
--               found, by its own), latest first ("the last one I purchased"), and joins each thing it took from.
--               Its cost is what it took at each purchase's price for one, its profit its net share (Deal.Net) of
--               the units it took less that cost. One that took nothing joins its listing's thing, or is its own
--   a listing's own state: SOLD (a sale ended it), CANCELLED (he was seen taking it down: a fact kept with its
--               record), EXPIRED (its 30 days have run), LISTED (on his list now, or no list of its guild read
--               since it went up says otherwise), else CANCELLED (derived: a list of its guild read after it went
--               up no longer held it). A cancel seen and one derived agree: the list read after a cancel lacks the
--               listing; a listing seen taken down is never on his list as well (Standing passes it by), nor ended
--               by a sale after it
--   a lot       the units that share one fate, a row of All Trades: a sale, or a listing on the market now, with
--               the units it drew from his purchases (one row however many purchases it drew on); the units of a
--               purchase listed nowhere and not sold (its held lot); a thing he never bought. A purchase's units
--               on the market are allotted to the listings on the market in the order they went up, each listing
--               no more than the purchase has left unsold and unallotted, then a listing still short of its units
--               takes them from his other purchases made by its time with units held, latest first; so every unit
--               of a purchase is in one lot only: its held units, its sales' units and its listings' units sum to its units. A listing on the
--               market or a sale that drew none and is not a thing's first is a lot of its own (not bought here);
--               so is each sale and each listing on the market in a thing he never bought, beyond the one its
--               row speaks of. A thing he never bought whose latest listing is off the market with all its
--               units up again in another thing has no row: its goods' row is there
--   a thing's state, one word for the whole of it, the least advanced of its units:
--               a thing he bought: FLIPPED (every unit sold), RELISTED (every unit sold or on the market now, some
--               on the market), else BOUGHT (a listing of it that was taken down or ran out gave its units back);
--               a thing he never bought: SOLD (a sale in it), LISTED (a listing of it on the market now), else its
--               latest listing's CANCELLED or EXPIRED
-- Nothing is stored that a later record could contradict: every result is derived here, each reading anew.
--
--   Matching.New(now, runS, matchS) -> M    a holder for one reading at `now`; a listing runs `runS`; a listing's
--                                   record and its sighting on a list lie within `matchS`
--   Matching.Add(M, sort, guildId, item, kind, units, price, time, fair, live, taken) -> slot
--                                   one record (sort BOUGHT 1, SOLD 2, LISTED 3; price for the whole; fair the Fair
--                                   Price for one kept with it, 0 none; live: a listing caught as he posted it, its
--                                   time his own minute, or a sale booked from its mail that the history's has not
--                                   yet taken (M.mailed); taken: when a listing was seen taken down, 0 or nil none)
--   Matching.Standing(M, guildId, item, kind, units, price, ends) -> slot
--                                   one of his listings on his list now (facts/Own): the LISTED record it is (the
--                                   nearest put up within matchS of ends - runS), else a slot of its own
--   Matching.ListRead(M, guildId, at)  when the guild's list was last read whole (facts/Own's Own.At; 0 never)
--   Matching.Step(M, keep, deadlineMs) -> finished    matches items until Clock.Ms() reaches the deadline (one
--                                   item at least); keep is the share a sale leaves after fees (Deal.Net's)
--   Matching.Slim(M)                a holder matched whole, to be kept: what the matching alone read of it goes, a quarter of
--                                   it; no record is added or matched in it any more
--   Matching.STATE                  BOUGHT 1, RELISTED 2, FLIPPED 3, LISTED 4, SOLD 5, CANCELLED 6, EXPIRED 7:
--                                   also the State column's order
--   Matching.LOT                    HELD 1 (a purchase's units listed nowhere, not sold), DRAWN 2 (a sale or a
--                                   listing on the market: the units it drew from purchases, or none), THING 3 (a
--                                   thing he never bought): what M.lot holds, 0 for a record that is no row
--   Matching.Draws(M, slot, i) -> purchase, units   the lot's i-th draw on a purchase (nil past the last): a held
--                                   lot its own purchase and units held; a drawn lot each purchase it drew on
--   Matching.Held(M, purchase) -> units   its units listed nowhere and not sold
--   Matching.Stepped(M, slot) -> seconds  when the record's latest step was, once matched: a listing seen taken
--                                   down, that minute; one run out, its end; any other record its own time (a
--                                   listing gone from his list unseen has no time of its going: when it went up)
--   Matching.Lots(M) -> split, lots, summed, purchases   once matched: the purchases whose units went more than one
--                                   way, the lots they went into, and of every purchase, how many have the units of
--                                   the lots drawing on it summing to its units (summed from the lots, apart from
--                                   how they were made)
--
-- M.n, and by slot the record: M.sort, guild, item, kind, units, price, time, fair, slack (the margin of a listing's
-- time: 0 for one caught live), taken, standing; the results: M.state (a thing's, by its first slot; 0 for a record that
-- is not a first), listing (a listing's own state), sold (a purchase's units sold), up (a purchase's units on the
-- market now), paid (gold for one he paid: a purchase's price; a sale's or listing's purchases' cost for one; 0
-- none), covered (a sale's or a listing's units its purchases covered), cost, profit (a sale's on its covered
-- units; a thing's on its units sold), net (a sale's after fees), last and lastGuild (a thing's latest record's
-- time and guild), shown (the record whose price a thing's state speaks of: its latest sale, its listing on the
-- market, or the purchase), head (the thing the record belongs to: its first's slot; a first's, itself), lot
-- (Matching.LOT) and parts (the lots a purchase's units went into). A thing's ledger, its records after its first in
-- order: from link M.linkFirst[head], each link k holding M.kRec[k] (the record), M.kUnits[k] (what a sale took of the
-- purchase, or a listing on the market drew; what a listing covered as it went up) and M.kNext[k] (the next, 0 none);
-- a record's links, from M.recFirst[slot] through M.kSame[k], each in the ledger of M.kOwner[k]. M.done is true once
-- every item is matched. Nothing is kept between holders.
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Deal = GM.Deal

local Matching = {}

local BOUGHT, SOLD, LISTED = 1, 2, 3
Matching.BOUGHT, Matching.SOLD, Matching.LISTED = BOUGHT, SOLD, LISTED
local S_BOUGHT, S_RELISTED, S_FLIPPED, S_LISTED, S_SOLD, S_CANCELLED, S_EXPIRED = 1, 2, 3, 4, 5, 6, 7
Matching.STATE = { BOUGHT = S_BOUGHT, RELISTED = S_RELISTED, FLIPPED = S_FLIPPED, LISTED = S_LISTED, SOLD = S_SOLD,
  CANCELLED = S_CANCELLED, EXPIRED = S_EXPIRED }
local RANK = { [BOUGHT] = 1, [LISTED] = 2, [SOLD] = 3 }   -- at one minute: bought, then listed, then sold

local LOT_HELD, LOT_DRAWN, LOT_THING = 1, 2, 3
Matching.LOT = { HELD = LOT_HELD, DRAWN = LOT_DRAWN, THING = LOT_THING }

local FIELDS = { "sort", "guild", "item", "kind", "units", "price", "time", "fair", "slack", "taken", "after", "standing",
  "head", "state", "listing", "sold", "up", "paid", "covered", "cost", "profit", "net", "last", "lastGuild", "shown",
  "ends", "linkFirst", "linkLast", "spent", "made", "recFirst", "recLast", "lot", "parts", "drawn", "again", "mailed" }
-- Of them, those the matching alone reads (Matching.Slim).
local SCRATCH = { "slack", "after", "standing", "linkLast", "spent", "made", "recLast", "again" }

local min, sort = math.min, table.sort
local Round = Text.Round

-- Scratch of one item's matching, emptied in place: its records in order, its purchases, its listings, the
-- purchases a listing may cover, latest first.
local list, listLength = {}, 0
local can, nc = {}, 0
local bought, nb = {}, 0
local listed, nl = {}, 0
local cur = nil

function Matching.New(now, runS, matchS)
  local M = { n = 0, now = now, runS = runS, matchS = matchS, items = {}, itemCount = 0, first = {}, at = 0,
    done = false, listRead = {}, kRec = {}, kUnits = {}, kNext = {}, kOwner = {}, kSame = {}, kn = 0 }
  for i = 1, #FIELDS do
    M[FIELDS[i]] = {}
  end
  return M
end

function Matching.Add(M, sort, guildId, item, kind, units, price, time, fair, live, taken)
  local slot = M.n + 1
  M.n = slot
  M.sort[slot], M.guild[slot], M.item[slot], M.kind[slot] = sort, guildId, item, kind
  M.units[slot], M.price[slot], M.time[slot], M.fair[slot] = units, price, time, fair or 0
  M.slack[slot] = sort == LISTED and not live and M.matchS or 0
  M.taken[slot] = taken or 0
  M.mailed[slot] = sort == SOLD and live == true
  M.standing[slot] = false
  local first = M.first[item]
  if first == nil then
    M.itemCount = M.itemCount + 1
    M.items[M.itemCount] = item
  end
  M.after[slot] = first or 0
  M.first[item] = slot
  return slot
end

function Matching.Standing(M, guildId, item, kind, units, price, ends)
  local put = ends - M.runS
  local best, bestGap = nil, nil
  local at = M.first[item] or 0
  while at ~= 0 do
    if M.sort[at] == LISTED and not M.standing[at] and M.taken[at] == 0 and M.guild[at] == guildId
        and M.units[at] == units and M.price[at] == price then
      local gap = math.abs(M.time[at] - put)
      if gap <= M.matchS and (not bestGap or gap < bestGap) then
        best, bestGap = at, gap
      end
    end
    at = M.after[at]
  end
  best = best or Matching.Add(M, LISTED, guildId, item, kind, units, price, put, 0)
  M.standing[best] = true
  return best
end

function Matching.ListRead(M, guildId, at)
  M.listRead[guildId] = at
end

-- A record joins a thing: the thing's next link, also the record's next link (kSame, from recFirst).
local function Link(M, head, slot, units)
  local k = M.kn + 1
  M.kn = k
  M.kRec[k], M.kUnits[k], M.kNext[k], M.kOwner[k], M.kSame[k] = slot, units, 0, head, 0
  local last = M.linkLast[head]
  if last and last ~= 0 then
    M.kNext[last] = k
  else
    M.linkFirst[head] = k
  end
  M.linkLast[head] = k
  last = M.recLast[slot]
  if last ~= 0 then
    M.kSame[last] = k
  else
    M.recFirst[slot] = k
  end
  M.recLast[slot] = k
end

-- Records in order by what they hold; the slot only between records that hold the same.
local function Before(a, b)
  local M = cur
  local x, y = M.time[a], M.time[b]
  if x ~= y then return x < y end
  x, y = RANK[M.sort[a]], RANK[M.sort[b]]
  if x ~= y then return x < y end
  x, y = M.price[a], M.price[b]
  if x ~= y then return x < y end
  x, y = M.units[a], M.units[b]
  if x ~= y then return x < y end
  x, y = M.guild[a], M.guild[b]
  if x ~= y then return x < y end
  x, y = M.kind[a], M.kind[b]
  if x ~= y then return x < y end
  return a < b
end

local function Gather(M, item)
  local n, at = 0, M.first[item] or 0
  while at ~= 0 do
    n = n + 1
    list[n] = at
    at = M.after[at]
  end
  for i = n + 1, listLength do
    list[i] = nil
  end
  listLength = n
  return n
end

local function Start(M, s)
  M.head[s], M.state[s], M.listing[s], M.sold[s], M.up[s], M.paid[s] = s, 0, 0, 0, 0, 0
  M.covered[s], M.cost[s], M.profit[s], M.net[s], M.shown[s] = 0, 0, 0, 0, s
  M.last[s], M.lastGuild[s], M.ends[s], M.linkFirst[s], M.linkLast[s] = M.time[s], M.guild[s], 0, 0, 0
  M.spent[s], M.made[s] = 0, 0
  M.recFirst[s], M.recLast[s], M.lot[s], M.parts[s], M.drawn[s], M.again[s] = 0, 0, 0, 0, 0, 0
end

-- The purchases listing l (the i-th record in order) may cover, latest first, into `can`: those made by its time
-- plus its margin (the ones after it in order, within the margin, then the ones before it).
local function Candidates(M, l, i, n)
  local by = M.time[l] + M.slack[l]
  local last = i
  while last < n and M.time[list[last + 1]] <= by do
    last = last + 1
  end
  nc = 0
  for j = last, i + 1, -1 do
    if M.sort[list[j]] == BOUGHT then
      nc = nc + 1
      can[nc] = list[j]
    end
  end
  for b = nb, 1, -1 do
    nc = nc + 1
    can[nc] = bought[b]
  end
end

local function Cover(M, l, p, want)
  local c = min(want, M.units[p] - M.sold[p])
  if M.covered[l] == 0 then
    M.head[l] = p
  end
  Link(M, p, l, c)
  M.covered[l] = M.covered[l] + c
  return c, M.price[p] * c / M.units[p]
end

-- An earlier listing whose goods listing l may be: known off the market (taken down, run out, or its guild's list
-- read since it went up without it), and not ended after l went up, since goods still up then were not in l.
local function Freed(M, old, l)
  local ended = M.taken[old] > 0 and M.taken[old] or (M.ends[old] <= M.now and M.ends[old] or nil)
  if ended then
    return ended <= M.time[l] + M.slack[l]
  end
  return (M.listRead[M.guild[old]] or 0) > M.time[old]
end

-- Goods taken down and put up again: listing l, which no purchase covers, takes its units from his earlier
-- listings off the market unsold (Freed) with units not yet up again (M.again counts those that are), latest
-- first: on the first pass only from one with exactly its units left. It joins the thing of the first it took from.
local function Again(M, l)
  local want, first = M.units[l], true
  for pass = 1, 2 do
    for o = nl, 1, -1 do
      if want == 0 then
        return
      end
      local old = listed[o]
      local left = M.units[old] - M.again[old]
      if left > 0 and (left == want or pass == 2) and M.listing[old] == 0 and not M.standing[old]
          and Freed(M, old, l) then
        local took = min(want, left)
        if first then
          M.head[l], first = M.head[old], false
          Link(M, M.head[old], l, 0)
        end
        M.again[old], want = M.again[old] + took, want - took
      end
    end
  end
end

local function Listing(M, l, i, n)
  local want, paid = M.units[l], 0
  M.ends[l] = M.time[l] + M.runS
  Candidates(M, l, i, n)
  for k = 1, nc do                -- a stack bought and listed whole: the latest purchase with exactly its units left
    local p = can[k]
    if M.units[p] - M.sold[p] == want then
      local _, part = Cover(M, l, p, want)
      want, paid = 0, part
      break
    end
  end
  for k = 1, nc do
    local p = can[k]
    if want > 0 and M.units[p] - M.sold[p] > 0 then
      local c, part = Cover(M, l, p, want)
      want, paid = want - c, paid + part
    end
  end
  for k = 1, nc do can[k] = nil end
  if M.covered[l] > 0 then
    M.paid[l] = paid / M.covered[l]
  else
    Again(M, l)
  end
  nl = nl + 1
  listed[nl] = l
end

-- The listing a sale ends: same guild, units and price, the sale within its days; the earliest open that is off
-- his list now, else the earliest on it.
local function Ended(M, s)
  local t, onList = M.time[s], nil
  for i = 1, nl do
    local l = listed[i]
    if M.listing[l] == 0 and M.guild[l] == M.guild[s] and M.units[l] == M.units[s] and M.price[l] == M.price[s]
        and M.time[l] <= t and t <= M.ends[l] + M.matchS and (M.taken[l] == 0 or t <= M.taken[l]) then
      if not M.standing[l] then
        M.listing[l] = S_SOLD
        return l
      end
      onList = onList or l
    end
  end
  if onList then
    M.listing[onList] = S_SOLD
  end
  return onList
end

-- Sale s takes up to `want` units of purchase p not yet sold: one link a purchase a sale, however it took them.
local function TakeFrom(M, s, p, want, net)
  local c = min(want, M.units[p] - M.sold[p])
  if c <= 0 then
    return 0
  end
  local part = M.price[p] * c / M.units[p]
  M.sold[p] = M.sold[p] + c
  M.cost[s] = M.cost[s] + part
  M.spent[p], M.made[p] = M.spent[p] + part, M.made[p] + net * c / M.units[s]
  if M.covered[s] == 0 then
    M.head[s] = p
  end
  M.covered[s] = M.covered[s] + c
  local last = M.linkLast[p]
  if last ~= 0 and M.kRec[last] == s then
    M.kUnits[last] = M.kUnits[last] + c
  else
    Link(M, p, s, c)
  end
  return c
end

-- A sale takes units of the purchases its listing l covered, then of those made by `by`, latest first: returns the
-- units still wanted.
local function Take(M, s, want, by, net, l)
  local k = l and M.recFirst[l] or 0
  while k ~= 0 and want > 0 do
    local p = M.kOwner[k]
    if M.sort[p] == BOUGHT then
      want = want - TakeFrom(M, s, p, min(want, M.kUnits[k]), net)
    end
    k = M.kSame[k]
  end
  for b = nb, 1, -1 do
    local p = bought[b]
    if want > 0 and M.time[p] <= by then
      want = want - TakeFrom(M, s, p, want, net)
    end
  end
  return want
end

local function Sale(M, s, keep)
  local net = Deal.Net(M.price[s], keep)
  M.net[s] = net
  local l = Ended(M, s)
  M.listing[s] = l or 0
  Take(M, s, M.units[s], l and M.time[l] + M.slack[l] or M.time[s], net, l)
  local took = M.covered[s]
  if took > 0 then
    M.cost[s] = Round(M.cost[s])
    M.paid[s] = M.cost[s] / took
    M.profit[s] = (took >= M.units[s] and net or Round(net * took / M.units[s])) - M.cost[s]
  elseif l then
    M.head[s] = M.head[l]
    Link(M, M.head[l], s, 0)
  end
end

local function ListingState(M, l)
  if M.listing[l] == S_SOLD then
    return S_SOLD
  elseif M.taken[l] > 0 then
    return S_CANCELLED
  elseif M.ends[l] <= M.now then
    return S_EXPIRED
  elseif M.standing[l] or (M.listRead[M.guild[l]] or 0) <= M.time[l] then
    return S_LISTED
  end
  return S_CANCELLED
end

function Matching.Stepped(M, slot)
  local state = M.sort[slot] == LISTED and M.listing[slot]
  if state == S_CANCELLED and M.taken[slot] > 0 then
    return M.taken[slot]
  end
  return state == S_EXPIRED and M.ends[slot] or M.time[slot]
end

-- A listing on the market draws on the purchases it covered, each no more than it has left unsold and not drawn
-- on by a listing on the market put up before it: so no unit of a purchase is on the market twice.
local function Allot(M, l)
  local covered, paid = 0, 0
  local k = M.recFirst[l]
  while k ~= 0 do
    local p = M.kOwner[k]
    if M.sort[p] == BOUGHT then
      local a = min(M.kUnits[k], M.units[p] - M.sold[p] - M.up[p])
      M.kUnits[k] = a
      M.up[p] = M.up[p] + a
      covered, paid = covered + a, paid + M.price[p] * a / M.units[p]
    end
    k = M.kSame[k]
  end
  M.covered[l] = covered
  M.paid[l] = covered > 0 and paid / covered or 0
end

-- A listing on the market short of what it holds, once every listing has its own cover: the rest from his other
-- purchases of the item made by its time with units held, latest first (two listings that covered one purchase as
-- they went up, or a sale with no listing known that took units since on the market). Only a listing that covered a
-- purchase as it went up: one that covered none found no purchase with units unsold, and finds none now.
local function Fill(M, l)
  local by, covered = M.time[l] + M.slack[l], M.covered[l]
  local paid = M.paid[l] * covered
  for b = nb, 1, -1 do
    local p = bought[b]
    local a = min(M.units[l] - covered, Matching.Held(M, p))
    if a > 0 and M.time[p] <= by then
      local k = M.recFirst[l]
      while k ~= 0 and M.kOwner[k] ~= p do
        k = M.kSame[k]
      end
      if k ~= 0 then
        M.kUnits[k] = M.kUnits[k] + a
      else
        Link(M, p, l, a)
      end
      M.up[p] = M.up[p] + a
      covered, paid = covered + a, paid + M.price[p] * a / M.units[p]
    end
  end
  M.covered[l] = covered
  M.paid[l] = covered > 0 and paid / covered or 0
end

-- A thing's state, latest record, and the record its state speaks of, from its first record and its links.
local function Settle(M, h)
  local onMarket, lastListing, lastSale = nil, nil, nil
  local last, lastGuild = 0, M.guild[h]
  local up = 0
  local slot, k, units = h, M.linkFirst[h], 0
  while slot do
    local sort = M.sort[slot]
    if sort == LISTED then
      lastListing = slot
      if M.listing[slot] == S_LISTED then
        onMarket, up = slot, up + units
      elseif M.listing[slot] == S_SOLD then
        lastSale = lastSale or slot
      end
    elseif sort == SOLD then
      lastSale = slot
    end
    local stepped = Matching.Stepped(M, slot)
    if stepped >= last then
      last, lastGuild = stepped, M.guild[slot]
    end
    slot, units = k ~= 0 and M.kRec[k] or nil, k ~= 0 and M.kUnits[k] or 0
    k = k ~= 0 and M.kNext[k] or 0
  end
  M.last[h], M.lastGuild[h] = last, lastGuild
  local state, shown = nil, h
  if M.sort[h] == BOUGHT then
    M.paid[h] = M.price[h] / M.units[h]
    if M.sold[h] > 0 then
      M.cost[h] = Round(M.spent[h])
      M.profit[h] = Round(M.made[h]) - M.cost[h]
    end
    M.up[h] = up
    if M.sold[h] >= M.units[h] then
      state, shown = S_FLIPPED, lastSale or h
    elseif onMarket and M.sold[h] + up >= M.units[h] then
      state, shown = S_RELISTED, onMarket
    else
      state = S_BOUGHT
    end
  elseif lastSale and M.sort[lastSale] == SOLD then
    state, shown = S_SOLD, lastSale
  elseif onMarket then
    state, shown = S_LISTED, onMarket
  elseif lastListing then
    state, shown = M.listing[lastListing], lastListing
    if state == S_SOLD then           -- (its sale is not among his records yet: the listing reads as it ended)
      state = S_CANCELLED
    end
  else
    state = S_SOLD
  end
  M.state[h], M.shown[h] = state, shown
end

-- Whether a record is a fate a purchase's units can have: a sale, or a listing on the market now.
local function Fate(M, slot)
  return M.sort[slot] == SOLD or (M.sort[slot] == LISTED and M.listing[slot] == S_LISTED)
end

function Matching.Held(M, p)
  return M.units[p] - M.sold[p] - M.up[p]
end

-- The record's lot: a purchase its held units (and how many ways its units went); a thing he never bought; a fate
-- with the units it drew, or a fate that drew none and heads nothing (its thing's first a purchase).
local function Mark(M, s)
  if M.sort[s] == BOUGHT then
    local held = Matching.Held(M, s)
    local parts = held > 0 and 1 or 0
    local k = M.linkFirst[s]
    while k ~= 0 do
      if M.kUnits[k] > 0 and Fate(M, M.kRec[k]) then
        parts = parts + 1
      end
      k = M.kNext[k]
    end
    M.parts[s], M.lot[s] = parts, held > 0 and LOT_HELD or 0
  elseif M.head[s] == s then
    local last, state = M.shown[s], M.state[s]        -- (off the market with every unit up again elsewhere: no row)
    local elsewhere = (state == S_CANCELLED or state == S_EXPIRED) and M.again[last] >= M.units[last]
    M.lot[s] = elsewhere and 0 or LOT_THING
  elseif Fate(M, s) and (M.covered[s] > 0 or M.sort[M.head[s]] == BOUGHT or M.shown[M.head[s]] ~= s) then
    M.lot[s] = LOT_DRAWN
  end
end

function Matching.Draws(M, slot, i)
  if M.lot[slot] == LOT_HELD then
    return i == 1 and slot or nil, Matching.Held(M, slot)
  end
  local k = M.recFirst[slot] or 0
  while k ~= 0 do
    local p = M.kOwner[k]
    if M.sort[p] == BOUGHT and M.kUnits[k] > 0 then
      if i == 1 then
        return p, M.kUnits[k]
      end
      i = i - 1
    end
    k = M.kSame[k]
  end
  return nil
end

function Matching.Lots(M)
  local drawn = M.drawn
  for slot = 1, M.n do
    drawn[slot] = 0
  end
  for slot = 1, M.n do
    local i, p, units = 1, Matching.Draws(M, slot, 1)
    while p and M.lot[slot] ~= 0 do
      drawn[p] = drawn[p] + units
      i = i + 1
      p, units = Matching.Draws(M, slot, i)
    end
  end
  local split, lots, summed, purchases = 0, 0, 0, 0
  for slot = 1, M.n do
    if M.sort[slot] == BOUGHT then
      purchases = purchases + 1
      if M.parts[slot] > 1 then
        split, lots = split + 1, lots + M.parts[slot]
      end
      if drawn[slot] == M.units[slot] then
        summed = summed + 1
      end
    end
  end
  return split, lots, summed, purchases
end

local function MatchItem(M, item, keep)
  cur = M
  local n = Gather(M, item)
  sort(list, Before)
  nb, nl = 0, 0
  for i = 1, n do
    Start(M, list[i])
  end
  for i = 1, n do
    local s = list[i]
    local kind = M.sort[s]
    if kind == BOUGHT then
      nb = nb + 1
      bought[nb] = s
    elseif kind == LISTED then
      Listing(M, s, i, n)
    else
      Sale(M, s, keep)
    end
  end
  for i = 1, nl do
    local l = listed[i]
    M.listing[l] = ListingState(M, l)
  end
  for i = 1, nl do
    local l = listed[i]
    if M.listing[l] == S_LISTED then
      Allot(M, l)
    end
  end
  for i = 1, nl do
    local l = listed[i]
    if M.listing[l] == S_LISTED and M.covered[l] < M.units[l] and M.sort[M.head[l]] == BOUGHT then
      Fill(M, l)
    end
  end
  for i = 1, n do
    local s = list[i]
    if M.head[s] == s then
      Settle(M, s)
    end
  end
  for i = 1, n do
    Mark(M, list[i])
  end
  for i = 1, nb do bought[i] = nil end
  for i = 1, nl do listed[i] = nil end
  cur = nil
end

function Matching.Step(M, keep, deadlineMs)
  while M.at < M.itemCount do
    M.at = M.at + 1
    MatchItem(M, M.items[M.at], keep)
    if Clock.Ms() >= deadlineMs then
      break
    end
  end
  if M.at >= M.itemCount then
    M.done = true
    return true
  end
  return false
end

function Matching.Slim(M)
  M.first, M.items = nil, nil
  for i = 1, #SCRATCH do
    M[SCRATCH[i]] = nil
  end
end

GM.Matching = Matching
