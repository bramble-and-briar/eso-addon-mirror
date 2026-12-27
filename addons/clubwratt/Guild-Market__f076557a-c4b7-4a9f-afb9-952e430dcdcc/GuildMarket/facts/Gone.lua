-- Gone: what a going's figures are worked out from, and the one listing a guild's sale ends. Reads nothing of a
-- read: facts/Reads, the one writer of a going but a purchase's, asks it.
--
--   Gone.Seen(trader, whole, hour, now) -> seconds
--                               when a listing of a trader that ends at `hour` (Saved.Hours) was last seen standing:
--                               Still.SeenAt, as every page reads it (no read open). `whole` and `now` are its
--                               callers' (facts/Reads): the trader's last whole read is Traders.Info's, which equals
--                               `whole` at each call, and the clock is not read
--   Gone.Weights(trader, weigh, near) -> weights, moved
--                               by trader, what a cheaper copy there weighs beside one at `trader`: 1 where `near` says
--                               the two are, else what `weigh` says of it from 0 up (0.5 with no `weigh`: facts/Reads).
--                               Each is asked once, as it is first read, and stands until this is called again: then all
--                               given out are asked anew, and `moved` says whether one of them says otherwise (true too
--                               where they were of another trader or another weigh or near)
--   Gone.Clear(trader, item, kind, each, now [, weights]) -> 0 to 9
--                               a going's last digit: how clear a listing of `trader` asking `each` for one is, at
--                               `now`, of cheaper copies of its item and kind standing at other traders (Reads' header
--                               says how). Reads the item's listings by Copies.Read
--   Gone.Sold(trader, item, kind, units, price, time) -> i or nothing
--                               of the item's standing listings (the cursor left on the item), the one a sale at that
--                               trader's guild ended: of that kind, `units` in the stack, `price` for the stack, put up
--                               at or before the sale's `time` and last seen standing (Gone.Seen) before it. Nothing
--                               where none is, or two or more are: a sale names no listing, and of two alike none is
--                               known to be the one
--   Gone.Could(trader, ends, time) -> true or false
--                               whether a listing of the trader that ends at `ends` can be the one a sale at `time` ended:
--                               up then, and last seen standing (Gone.Seen) before it
--   Gone.Told(trader, item, kind, units, price, time) -> true or false
--                               whether a sale of the trader's guild's history, just kept (facts/Sales), is of a listing that is
--                               gone already: a going of those facts, not bought and not ended by a sale, whose window
--                               holds the sale's time (an hour either way: a going's is kept to the hour), more of them
--                               than sales before it in that time account for. So a listing a read found gone, sold, is
--                               not taken out a second time as another one alike
local GM = GuildMarket
local Saved = GM.Saved
local Listings = GM.Listings
local Goings = GM.Goings
local Sales = GM.Sales
local Copies = GM.Copies
local Traders = GM.Traders
local Still = GM.Still

local Gone = {}

local floor = math.floor
local RUN_S = 30 * 86400              -- a listing runs 30 days from when it was put up

function Gone.Seen(trader, _, hour)
  return Still.SeenAt(trader, Saved.OfHours(hour) - RUN_S, 0, 0)
end

local beside = { trader = nil, weigh = nil, near = nil, n = 0 }      -- whose weights are given out
local asked = {}                      -- the traders asked of

local function Weigh(at)
  if beside.near and beside.near(at, beside.trader) then
    return 1
  end
  local weight = beside.weigh and beside.weigh(at) or 0.5
  return type(weight) == "number" and weight >= 0 and weight or 0
end

local weights = setmetatable({}, { __index = function(given, at)
  local weight = Weigh(at)
  given[at], beside.n = weight, beside.n + 1
  asked[beside.n] = at
  return weight
end })

function Gone.Weights(trader, weigh, near)
  local moved = false
  if beside.trader ~= trader or beside.weigh ~= weigh or beside.near ~= near then
    beside.trader, beside.weigh, beside.near, moved = trader, weigh, near, true
    for at in pairs(weights) do
      weights[at] = nil
    end
    beside.n = 0
  end
  for k = 1, beside.n do
    local at = asked[k]
    local weight = Weigh(at)
    moved, weights[at] = moved or weight ~= weights[at], weight
  end
  return weights, moved
end

function Gone.Clear(trader, item, kind, each, now, given)
  Copies.Read(item, trader, now)
  given = given or Gone.Weights(trader, nil, nil)
  local eaches, kinds, traders, cheaper = Copies.each, Copies.kind, Copies.trader, 0
  for j = 1, Copies.Count() do
    local theirs = eaches[j]
    if theirs < each and kinds[j] == kind then
      cheaper = cheaper + given[traders[j]] * (each - theirs) / each
    end
  end
  return floor(9 / (1 + cheaper) + 0.5)
end

-- (An end is kept to the nearest hour: half an hour either way.)
function Gone.Could(trader, ends, time)
  return ends - RUN_S <= time + 1800 and ends + 1800 >= time and Gone.Seen(trader, nil, Saved.Hours(ends)) < time
end

function Gone.Sold(trader, item, kind, units, price, time)
  local found, count = nil, 0
  for i = 1, Listings.Open(item) do
    local itsKind, at, stack, itsPrice, ends = Listings.Read(i)
    if at == trader and itsKind == kind and stack == units and itsPrice == price and Gone.Could(trader, ends, time) then
      found, count = i, count + 1
    end
  end
  return count == 1 and found or nil
end

function Gone.Told(trader, item, kind, units, price, time)
  local went, ended, from, to = 0, 0, time, time
  for i = 1, Goings.Open(item) do
    local itsKind, at, stack, itsPrice, when, how, _, window = Goings.Read(i)
    local first, last = when - (window + 1) * 3600, when + 3600
    if at == trader and itsKind == kind and stack == units and itsPrice == price and how ~= Goings.BOUGHT
        and first <= time and time <= last then
      from, to = first < from and first or from, last > to and last or to
      if Goings.Ended(i) then
        ended = ended + 1
      else
        went = went + 1
      end
    end
  end
  if went == 0 then
    return false
  end
  local guildId, sales = Traders.Guild(trader), 0
  for i = 1, Sales.Open(item) do
    local itsKind, itsGuild, quantity, itsPrice, at, own = Sales.Read(i)
    if itsGuild == guildId and not own and itsKind == kind and quantity == units and itsPrice == price and at >= from
        and at <= to then
      sales = sales + 1
    end
  end
  return sales - ended <= went
end

GM.Gone = Gone
