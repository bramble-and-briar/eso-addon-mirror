-- Listings: every listing believed to stand, each once, by item.
--
--   Listings.Open(item) -> n        how many listings the item has; the cursor is the module's, good for this step
--   Listings.Read(i) -> kind, trader, stack, price, ends, seller
--                                   the cursor's i-th listing: the item's kind it is of, the trader's number,
--                                   the stack, the price of the whole stack, when it ends (seconds since 1970,
--                                   kept to the nearest hour), the seller's place among that trader's sellers
--                                   (0: none). A listing past its end is still read: the reader passes over it
--                                   by Listings.Stands
--   Listings.Stands(ends, now) -> true or false
--                                   THE one rule for "this listing still stands at `now`": its end is after `now`;
--                                   at its end it stands no more. Every reader of a listing's end asks it: the
--                                   standing listings (ends on the hour), his own (Own, to the minute), the Buy
--                                   List's entries
--   Listings.Match(item, kind, trader, stack, price, hour, seller,
--                  item, kind, trader, stack, price, hour, seller) -> grade, apart
--                                   THE one answer to "is this the same listing?": the listing sought, then one held
--                                   against it. The grades, the best first (a caller names the lowest it takes):
--                                     Listings.SAME     the same item, kind, trader, stack and price; the seller
--                                                       sought, its end within END_APART_H of the end sought
--                                     Listings.MOVED    the same but for the end: every end at the trader is off, or
--                                                       its seller put it up again as it was
--                                     Listings.ALIKE    the same but for the seller, at any end: as good to him who
--                                                       buys it, and another listing
--                                     Listings.CHEAPER  the item, kind, stack and trader, for less gold
--                                     0                 none of these: another thing, or dearer
--                                   An `hour` or `seller` sought as nil is not known and not asked for; of the one
--                                   held, a value not known is a value like any other (0), and is not the one asked
--                                   for. The price is the stack's, `hour` its end in hours (Saved.Hours), `apart` the
--                                   hours between the two ends (0 where none is sought). A trader and a seller are
--                                   named by whatever names them on both sides: a number, a place, a guild's id, a
--                                   name. No garbage
--   Listings.Better(grade, apart, best, bestApart) -> true or false
--                                   which of several to take: the better grade, then the nearer end; of two equal in
--                                   both the first met stands. `best` nil: none is held yet
--                                   What asks neither, since it is not that question:
--                                     Gone.Sold, Own.Take    a sale, a cancel: it has no end and names no seller, so
--                                                            it is held to a window of time (engine/ItemFates,
--                                                            capture/Journal, capture/SaleMail and features/journal/
--                                                            Matching the same, among the records of sales)
--                                     Figures.Find           the listings of some terms, one after another: a price's
--                                                            verdict is one for all of them, and a caller that needs
--                                                            the one listing asks Match of each
--                                     features/item/Listings which row of listings equal in all of it a row is
--   Listings.Add(item, kind, trader, stack, price, ends, seller) -> true or false
--                                   adds a listing. Refused (false, nothing written): a stack under 1 or over
--                                   8,099, a price under 0 or over 5,904,899,999, a kind or trader outside 1 to
--                                   8,099. A seller's place over 8,099 is kept as 0
--   Listings.Seek(item, kind, trader, stack, price, hour, seller) -> i or nothing
--                                   opens the item and finds the same listing among its own (Listings.Match, SAME),
--                                   the nearest end first; a seller of nil is not asked for
--   Listings.Remove(i)              takes the cursor's i-th listing out
--   Listings.Out(item, kind, trader, stack, price, hour, seller)
--                                   takes out the listing of exactly these facts, `hour` its end in hours. It is there: its
--                                   caller read it, and the item's version has not moved since. The cursor is left alone
--   Listings.Settle(item)           what was taken out of the item is written out as opening it would (Runs.Settle)
--   Listings.Version(item)          rises whenever the item's listings change
--   Listings.Move(from, into, raise, most, traders) -> moved, left
--                                   a fold's part: moves up to `most` of one item's listings to another, each
--                                   kind raised by `raise`, adding before it removes, in this one step; the
--                                   traders they stand at are added to the list `traders`
--   Listings.Retain(now [, gone])   sets what the store's merges shed from the runs they write: a listing over
--                                   an hour past its end at `now`; a trader that `gone` (a table by trader number)
--                                   holds is taken out of it where a listing of it is kept. nil: nothing is shed.
--                                   Empties the count below
--   Listings.Shed()                 by trader, the listings merges shed since they were last told: a table that
--                                   upkeep empties as it tells the traders, at each stretch folded
--   Listings.Store()                the Runs store, for upkeep's merges
--
-- Add, Remove and Move note the item for "item touched"; the caller ends its step with Saved.Flush.
--
-- What is saved, at world.listings: a `Runs` store by item of 16-byte records: kind 2 digits, trader 2, stack 2,
-- price 5, end 3 (hours since 2026), seller 2.
local GM = GuildMarket
local Digits = GM.Digits
local Runs = GM.Runs
local Saved = GM.Saved

local Listings = {}

local Get2, Get3, Get5, Put, VALUE = Digits.Get2, Digits.Get3, Digits.Get5, Digits.Put, Digits.VALUE
local byte = string.byte
local EPOCH = Saved.EPOCH

Listings.SAME, Listings.MOVED, Listings.ALIKE, Listings.CHEAPER = 4, 3, 2, 1
local SAME, MOVED, ALIKE, CHEAPER = 4, 3, 2, 1
-- How many hours apart the two ends of one listing may stand: the game gives a time left in seconds, read at two
-- moments, and an end is kept to the nearest hour, so one listing's may round to two hours side by side. Of the
-- owner world's 115,938 standing listings 16 have a twin alike in trader, kind, stack and price, none within an hour.
local END_APART_H = 1

local WIDTH = 16
local MOST2, MOST5 = Digits.Most(2), Digits.Most(5)

local R = nil
local cutoff = nil      -- the hour before which a merge sheds a listing; nil: it sheds nothing
local spent = nil       -- the traders taken to have no listing left: one a merge keeps shows it has
local shed = {}

local function Keep(text, at)
  if Get3(text, at + 11) < cutoff then
    return false
  end
  local trader = spent and Get2(text, at + 2)
  if trader and spent[trader] then
    spent[trader] = nil
  end
  return true
end

local function Count(text, at)
  local trader = Get2(text, at + 2)
  shed[trader] = (shed[trader] or 0) + 1
end

Saved.Part("listings", function(world)
  return world.listings == nil or Runs.Valid(world.listings)
end, function(world)
  R = Runs.Attach(world, "listings", WIDTH)
  R.shed = Count
  Listings.Retain(nil)
  Saved.Store("listings", R)
end, function()
  Runs.Flush(R)
end, function()
  return Runs.Waits(R)
end)

function Listings.Store()
  return R
end

function Listings.Open(item)
  return Runs.Open(R, item)
end

-- (The record's sixteen digits in one call, not a call a field: a heavy item's walk is hundreds of these.)
function Listings.Read(i)
  local text, at = Runs.At(R, i)
  local a, b, c, d, e, f, g, h, j, k, l, m, n, o, p, q = byte(text, at, at + 15)
  return VALUE[a] * 90 + VALUE[b], VALUE[c] * 90 + VALUE[d], VALUE[e] * 90 + VALUE[f],
    (((VALUE[g] * 90 + VALUE[h]) * 90 + VALUE[j]) * 90 + VALUE[k]) * 90 + VALUE[l],
    EPOCH + ((VALUE[m] * 90 + VALUE[n]) * 90 + VALUE[o]) * 3600, VALUE[p] * 90 + VALUE[q]
end

function Listings.Stands(ends, now)
  return ends > now
end

function Listings.Match(item, kind, trader, stack, price, hour, seller, itsItem, itsKind, itsTrader, itsStack, itsPrice,
    itsHour, itsSeller)
  if itsItem ~= item or itsKind ~= kind or itsTrader ~= trader or itsStack ~= stack or itsPrice > price then
    return 0, 0
  end
  local apart = 0
  if hour then
    apart = itsHour > hour and itsHour - hour or hour - itsHour
  end
  if itsPrice < price then
    return CHEAPER, apart
  elseif seller ~= nil and itsSeller ~= seller then
    return ALIKE, apart
  end
  return apart <= END_APART_H and SAME or MOVED, apart
end

function Listings.Better(grade, apart, best, bestApart)
  return best == nil or grade > best or (grade == best and apart < bestApart)
end

-- One listing's record, its end given in hours, into the store's buffer.
local function Record(kind, trader, stack, price, hour, seller)
  local rec = R.rec
  Put(rec, 0, kind, 2)
  Put(rec, 2, trader, 2)
  Put(rec, 4, stack, 2)
  Put(rec, 6, price, 5)
  Put(rec, 11, hour, 3)
  Put(rec, 14, seller, 2)
end

local function Write(item, kind, trader, stack, price, hour, seller)
  Record(kind, trader, stack, price, hour, seller)
  Runs.Add(R, item)
  Saved.Touch(item)
end

function Listings.Add(item, kind, trader, stack, price, ends, seller)
  if not (Digits.Fits(stack, 2) and stack >= 1 and Digits.Fits(price, 5) and Digits.Fits(kind, 2) and kind >= 1
      and Digits.Fits(trader, 2) and trader >= 1) then
    return false
  end
  if not Digits.Fits(seller, 2) then
    seller = 0
  end
  local hour = Saved.Hours(ends)
  Write(item, kind, trader, stack, price, hour < Digits.Most(3) and hour or Digits.Most(3), seller)
  return true
end

function Listings.Seek(item, kind, trader, stack, price, hour, seller)
  local best, bestGrade, bestApart = nil, nil, 0
  for i = 1, Runs.Open(R, item) do
    local text, at = Runs.At(R, i)
    local grade, apart = Listings.Match(item, kind, trader, stack, price, hour, seller, item, Get2(text, at),
      Get2(text, at + 2), Get2(text, at + 4), Get5(text, at + 6), Get3(text, at + 11), Get2(text, at + 14))
    if grade >= SAME and Listings.Better(grade, apart, bestGrade, bestApart) then
      best, bestGrade, bestApart = i, grade, apart
    end
  end
  return best
end

function Listings.Remove(i)
  Saved.Touch(R.ckey)
  Runs.Remove(R, i)
end

function Listings.Out(item, kind, trader, stack, price, hour, seller)
  Record(kind, trader, stack, price, hour, seller)
  Saved.Touch(item)
  Runs.Take(R, item)
end

function Listings.Settle(item)
  Runs.Settle(R, item)
end

function Listings.Version(item)
  return Runs.Version(R, item)
end

function Listings.Move(from, into, raise, most, traders)
  local n = Runs.Open(R, from)
  local moved = n < most and n or most
  local count = #traders
  for i = 1, moved do
    local text, at = Runs.At(R, i)
    local trader = Get2(text, at + 2)
    Write(into, Get2(text, at) + raise, trader, Get2(text, at + 4), Get5(text, at + 6), Get3(text, at + 11),
      Get2(text, at + 14))
    Runs.Remove(R, i)
    count = count + 1
    traders[count] = trader
  end
  if moved > 0 then
    Saved.Touch(from)
  end
  return moved, n - moved
end

function Listings.Retain(now, gone)
  for trader in pairs(shed) do
    shed[trader] = nil
  end
  if now then
    cutoff, spent = Saved.Hours(now) - 1, gone
    R.keep = Keep
  else
    cutoff, spent = nil, nil
    R.keep = nil
  end
end

function Listings.Shed()
  return shed
end

GM.Listings = Listings
