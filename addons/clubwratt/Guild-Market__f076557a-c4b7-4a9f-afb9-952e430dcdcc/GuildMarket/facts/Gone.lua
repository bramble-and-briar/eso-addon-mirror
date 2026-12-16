-- Gone: what a going's figures are worked out from, and the one listing a guild's sale ends. Reads nothing of a
-- read: facts/Reads, the one writer of a going but a purchase's, asks it.
--
--   Gone.Seen(trader, whole, hour, now) -> seconds
--                               when a listing of a trader that ends at `hour` (Saved.Hours) was last seen standing:
--                               Still.SeenAt, as every page reads it (no read open). `whole` and `now` are its
--                               callers' (facts/Reads): the trader's last whole read is Traders.Info's, which equals
--                               `whole` at each call, and the clock is not read
--   Gone.Clear(trader, item, kind, each, now, weigh, near) -> 0 to 9
--                               a going's last digit: how clear a listing of `trader` asking `each` for one is, at
--                               `now`, of cheaper copies of its item and kind standing at other traders (Reads' header
--                               says how). Leaves the listings' cursor on the item
--   Gone.Sold(trader, item, kind, units, price, time) -> i or nothing
--                               of the item's standing listings (the cursor left on the item), the one a sale at that
--                               trader's guild ended: of that kind, `units` in the stack, `price` for the stack, put up
--                               at or before the sale's `time` and last seen standing (Gone.Seen) before it. Nothing
--                               where none is, or two or more are: a sale names no listing, and of two alike none is
--                               known to be the one
local GM = GuildMarket
local Saved = GM.Saved
local Listings = GM.Listings
local Traders = GM.Traders
local Still = GM.Still

local Gone = {}

local floor = math.floor
local RUN_S = 30 * 86400              -- a listing runs 30 days from when it was put up

function Gone.Seen(trader, _, hour)
  return Still.SeenAt(trader, Saved.OfHours(hour) - RUN_S, 0, 0)
end

function Gone.Clear(trader, item, kind, each, now, weigh, near)
  local cheaper = 0
  for j = 1, Listings.Open(item) do
    local itsKind, at, stack, price, ends = Listings.Read(j)
    if itsKind == kind and at ~= trader and Listings.Stands(ends, now) and price / stack < each then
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

function Gone.Sold(trader, item, kind, units, price, time)
  local whole = Traders.Info(trader)
  local found, count = nil, 0
  for i = 1, Listings.Open(item) do
    local itsKind, at, stack, itsPrice, ends = Listings.Read(i)
    -- (an end is kept to the nearest hour: half an hour either way)
    if at == trader and itsKind == kind and stack == units and itsPrice == price and ends - RUN_S <= time + 1800
        and ends + 1800 >= time and Gone.Seen(trader, whole, Saved.Hours(ends), time) < time then
      found, count = i, count + 1
    end
  end
  return count == 1 and found or nil
end

GM.Gone = Gone
