-- IndexGone: by trader, the items with a going at it and no standing listing there, which a move of that trader's
-- own figures marks beside the items it lists (Index.Mark): the chance of a going reads its trader's figures. Held
-- in memory for the UI load; an item is noted from its making (Elsewhere, then Note) or, taken back as trusted from
-- the copy kept across a UI load (engine/IndexKept), from its facts as its making reads them (Lodge), so that its
-- numbers can be trusted without a making. Never let go in a UI load: an item noted stays noted (a mark too many
-- makes an item anew, never a wrong number).
--
--   IndexGone.Elsewhere() -> 1 or 0    1 where the item Evidence.In holds (its making) has a going at a trader it has
--                                      no standing listing at
--   IndexGone.Note(item)               notes that item under each such trader (after Elsewhere, in the same making)
--   IndexGone.Lodge(item, now)         the same from the item's facts: its goings of a stack, its listings of a stack
--                                      standing at `now` (as engine/Figures reads them)
--   IndexGone.At(trader) -> list or nil  the items noted under the trader, in rising order, each once
--   IndexGone.Reset()                  nothing noted (for the tests: a UI load)
local GM = GuildMarket
local Listings = GM.Listings
local Goings = GM.Goings
local In = GM.Evidence.In

local IndexGone = {}

local floor = math.floor
local goneAt = {}              -- by trader: the items noted, in rising order
local listedRun, run = {}, 0   -- by trader: the run of the item looked at that lists it there

function IndexGone.Elsewhere()
  if In.goings == 0 then
    return 0
  end
  run = run + 1
  for i = 1, In.listings do
    listedRun[In.listingTrader[i]] = run
  end
  for i = 1, In.goings do
    if listedRun[In.goingTrader[i]] ~= run then
      return 1
    end
  end
  return 0
end

-- Notes the item under the trader, once, in rising order.
local function Enter(trader, item)
  local gone = goneAt[trader]
  if not gone then
    gone = {}
    goneAt[trader] = gone
  end
  local lo, hi = 1, #gone
  while lo <= hi do
    local mid = floor((lo + hi) / 2)
    if gone[mid] < item then
      lo = mid + 1
    else
      hi = mid - 1
    end
  end
  if gone[lo] ~= item then
    table.insert(gone, lo, item)
  end
end

function IndexGone.Note(item)
  for i = 1, In.goings do
    local trader = In.goingTrader[i]
    if listedRun[trader] ~= run then
      Enter(trader, item)
    end
  end
end

function IndexGone.Lodge(item, now)
  run = run + 1
  for i = 1, Listings.Open(item) do
    local _, trader, stack, _, ends = Listings.Read(i)
    if stack > 0 and Listings.Stands(ends, now) then
      listedRun[trader] = run
    end
  end
  for i = 1, Goings.Open(item) do
    local _, trader, stack = Goings.Read(i)
    if stack > 0 and listedRun[trader] ~= run then
      Enter(trader, item)
    end
  end
end

function IndexGone.At(trader)
  return goneAt[trader]
end

function IndexGone.Reset()
  for trader in pairs(goneAt) do
    goneAt[trader] = nil
  end
end

GM.IndexGone = IndexGone
