-- MarketHeavy: the rows of the Buy List and of the Shopping List on the Market whose item is too heavy to make as a row is
-- drawn (Readings.Long). Such a row is worded from what its last making left, kept for it (MarketList, ShoppingRows), and
-- blank but for its own facts until the first; where the item's facts or what all items share moved since
-- (Figures.Rests), it is made again behind the row, a share of each frame (engine/Later). Once the last of those wanted is
-- made the place is asked again, so its row has its figures and its place in the order.
--
--   Heavy.Begin(rows)              a reading of either list hands its rows
--   Heavy.Keep(kept, item, now)    marks a kept record as of the making just made
--   Heavy.Fresh(kept, item, now) -> true or false    whether a kept record is of the facts of now
--   Heavy.Ask(item, row, take)     the item is wanted for the row: take(row, F) is called in the step that has it made
--   Heavy.Till(cancel) -> fn       the reading's cancel, with the making under way ended too
local GM = GuildMarket
local Figures = GM.Figures
local Later = GM.Later
local Shell = GM.Shell

local Heavy = {}

local drawn = nil               -- the rows of the last reading
local waiting = {}              -- by item: by row, its take

local later = Later.New("a heavy item of the Market's lists", function(item, F)
  local takes = waiting[item]
  waiting[item] = nil
  for row, take in pairs(takes or {}) do
    take(row, F)
  end
  if next(waiting) == nil and drawn and drawn:Live() then
    Shell.Again()
  end
end)

function Heavy.Begin(rows)
  drawn = rows
end

function Heavy.Keep(kept, item, now)
  kept.facts, kept.shared = Figures.Rests(item, now)
end

function Heavy.Fresh(kept, item, now)
  local facts, shared = Figures.Rests(item, now)
  return kept.facts == facts and kept.shared == shared
end

function Heavy.Ask(item, row, take)
  local takes = waiting[item] or {}
  waiting[item] = takes
  takes[row] = take
  Later.Ask(later, item)
end

function Heavy.Till(cancel)
  return function()
    cancel()
    Later.Clear(later)
    for item in pairs(waiting) do
      waiting[item] = nil
    end
  end
end

GM.MarketHeavy = Heavy
