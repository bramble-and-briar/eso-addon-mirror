-- Copies: an item's standing listings read once, for all that a listing that went is held against: the copies of it at
-- the other traders (Gone.Clear, Beside.Of) and, of its own trader's, the one it was. A heavy item has hundreds of
-- listings at a hundred traders, so one walk of them serves every listing of it that goes, and the walk can be left
-- half way at a deadline. Reads Listings only, and takes out through it.
--
--   Copies.Read(item, trader, now [, deadlineMs]) -> finished
--                               reads the item's listings as they stand at `now`: those at `trader`, all of them, and
--                               those of every other trader that stand (Listings.Stands). Nothing is read where the walk
--                               kept is this one and the item's version has not moved; one left at its deadline goes on
--                               where it was, and one whose item moved meanwhile begins again. Leaves the listings'
--                               cursor on the item where it reads
--   Copies.Count() -> n ; Copies.each[j], Copies.kind[j], Copies.trader[j]
--                               the copies at the other traders, in the item's order: the price for one, the kind and
--                               the trader's number
--   Copies.Prices(kind) -> list, n   their prices for one of that kind, the least first; good until the next call
--   Copies.Own(kind, stack, price, hour, seller) -> hour or nothing
--                               of the trader's own not yet given out, the same listing (Listings.Match, SAME; the
--                               nearest end first): its end in hours. It is given out: a second one asked for alike is
--                               another
--   Copies.Out(item, kind, trader, stack, price, hour, seller)
--                               takes that listing out of the standing ones (Listings.Out); the walk kept stands on
--   Copies.Number() -> n        rises as a walk begins: what was given out of one walk is known by the next to nobody
--   Copies.Let()                lets the walk go: the next Read begins anew
local GM = GuildMarket
local Clock = GM.Clock
local Saved = GM.Saved
local Listings = GM.Listings

local Copies = {}

local sort = table.sort
local PIECE = 32              -- listings read between two looks at the clock: a third of a millisecond of the console's
local SAME = Listings.SAME

local c = { item = nil, trader = 0, now = 0, version = 0, at = 1, whole = false, n = 0, own = 0, number = 0 }
local each, kindOf, traderOf = {}, {}, {}
local ownKind, ownStack, ownPrice, ownHour, ownSeller = {}, {}, {}, {}, {}     -- (a stack of 0: given out)
local prices, priced = {}, { kind = nil, n = 0 }

Copies.each, Copies.kind, Copies.trader = each, kindOf, traderOf

function Copies.Count()
  return c.n
end

function Copies.Number()
  return c.number
end

function Copies.Let()
  c.item = nil
end

function Copies.Read(item, trader, now, deadlineMs)
  if c.item ~= item or c.trader ~= trader or c.now ~= now or c.version ~= Listings.Version(item) then
    c.item, c.trader, c.now, c.version, c.number = item, trader, now, Listings.Version(item), c.number + 1
    c.at, c.whole, c.n, c.own, priced.kind = 1, false, 0, 0, nil
  end
  if c.whole then
    return true
  end
  local last = Listings.Open(item)
  repeat
    local n, own = c.n, c.own
    for i = c.at, math.min(last, c.at + PIECE - 1) do
      local kind, at, stack, price, ends, seller = Listings.Read(i)
      if at == trader then
        own = own + 1
        ownKind[own], ownStack[own], ownPrice[own], ownHour[own], ownSeller[own] = kind, stack, price, Saved.Hours(ends), seller
      elseif Listings.Stands(ends, now) then
        n = n + 1
        each[n], kindOf[n], traderOf[n] = price / stack, kind, at
      end
    end
    c.n, c.own, c.at = n, own, c.at + PIECE
    c.whole = c.at > last
  until c.whole or (deadlineMs and Clock.Ms() >= deadlineMs)
  return c.whole
end

function Copies.Prices(kind)
  if priced.kind ~= kind then
    local n = 0
    for j = 1, c.n do
      if kindOf[j] == kind then
        n = n + 1
        prices[n] = each[j]
      end
    end
    for k = n + 1, #prices do
      prices[k] = nil
    end
    sort(prices)
    priced.kind, priced.n = kind, n
  end
  return prices, priced.n
end

function Copies.Own(kind, stack, price, hour, seller)
  local item, trader = c.item, c.trader
  local best, bestGrade, bestApart = nil, nil, 0
  for k = 1, c.own do
    if ownPrice[k] == price and ownStack[k] == stack then
      local grade, apart = Listings.Match(item, kind, trader, stack, price, hour, seller, item, ownKind[k], trader, stack,
        price, ownHour[k], ownSeller[k])
      if grade >= SAME and Listings.Better(grade, apart, bestGrade, bestApart) then
        best, bestGrade, bestApart = k, grade, apart
      end
    end
  end
  if best then
    ownStack[best] = 0
    return ownHour[best]
  end
  return nil
end

function Copies.Out(item, kind, trader, stack, price, hour, seller)
  local kept = c.item == item and c.version == Listings.Version(item)
  Listings.Out(item, kind, trader, stack, price, hour, seller)
  if kept then
    c.version = Listings.Version(item)
  end
end

GM.Copies = Copies
