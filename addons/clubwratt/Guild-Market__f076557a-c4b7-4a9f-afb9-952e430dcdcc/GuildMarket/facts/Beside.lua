-- Beside: what stood beside a listing at the other traders as it went: where its price for one fell against the
-- median price for one of its item and kind's listings standing there, and how many of those asked less. Every
-- other trader counts alike: no trader's rank or nearness enters it (the going's last digit, Gone.Clear, weighs
-- them, and stays as it is). Reads the standing listings; writes nothing; feeds no figure.
--
--   Beside.Of(trader, item, kind, each, now) -> band, cheaper
--                               of the listings of the item and kind standing at `now` at traders other than
--                               `trader`: the band of `each` against the median of their prices for one, and how
--                               many asked less for one than `each`, held at Beside.CHEAPER_MOST. Reads the item's
--                               listings by Copies.Read
--   The bands, a definition (sale-model-vetting.md, the review's "collecting step" 1): Beside.UNDER_HALF 1 (under
--   half the median), Beside.UNDER 2 (half the median to under it), Beside.OVER 3 (the median to twice it),
--   Beside.OVER_TWICE 4 (over twice it), Beside.NONE 5 (none stood). 0 is kept for "not kept" (facts/Goings)
local GM = GuildMarket
local Digits = GM.Digits
local Copies = GM.Copies

local Beside = {}

Beside.UNDER_HALF, Beside.UNDER, Beside.OVER, Beside.OVER_TWICE, Beside.NONE = 1, 2, 3, 4, 5
-- The cheaper copies are counted up to what one digit of a going's record holds.
Beside.CHEAPER_MOST = Digits.Most(1)

local floor = math.floor

function Beside.Of(trader, item, kind, each, now)
  Copies.Read(item, trader, now)
  local eaches, n = Copies.Prices(kind)
  if n == 0 then
    return Beside.NONE, 0
  end
  local cheaper, above = 0, n + 1             -- (the last price under `each` lies between them)
  while above - cheaper > 1 do
    local mid = floor((cheaper + above) / 2)
    if eaches[mid] < each then
      cheaper = mid
    else
      above = mid
    end
  end
  if cheaper > Beside.CHEAPER_MOST then
    cheaper = Beside.CHEAPER_MOST
  end
  local half = floor((n + 1) / 2)
  local median = n % 2 == 1 and eaches[half] or (eaches[half] + eaches[half + 1]) / 2
  if each < median / 2 then
    return Beside.UNDER_HALF, cheaper
  elseif each < median then
    return Beside.UNDER, cheaper
  elseif each <= median * 2 then
    return Beside.OVER, cheaper
  end
  return Beside.OVER_TWICE, cheaper
end

GM.Beside = Beside
