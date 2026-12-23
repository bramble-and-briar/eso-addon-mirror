-- IndexReach: when a move of something items share reaches those that read it: a new outside table, and a trader.
--
-- A NEW OUTSIDE TABLE comes with the set of the ids whose figures moved (facts/Outside). Every item is looked at once, and
-- one with a kind of such an id is marked; the set goes in the step that marks the last, so a walk the UI's going cuts short
-- is walked again from its start. engine/Index has the walk done before it judges any record, and begins it at the
-- Market's first need: until then the set, saved with the copy, stands for the marks.
--
-- A TRADER. A listing weighs its trader's rank, so every read moves
-- the figures of thousands of items a little, and nearly always no price. Such a move marks nothing: it reaches the order
-- the Market keeps when the item is next made, within a day, as the clock's own drift does, and a figure shown is made
-- fresh in any case. A move this file calls far marks the items at once: the rank moved by FAR twentieths or more since
-- the trader's items were last marked, or the trader became one of the player's own guilds' or stopped being one (its
-- listings and goings are then weighed by another rule).
--
-- FAR is 5 of the scale's 20: measured over 14 groups of reads on the owner's world, the lists it leaves miss 9 of 5,040
-- deal rows once the work has settled, for 42% of the makings of marking every move; 3 and 4 cost more and find no more.
--
-- What a trader's items were last marked at, its standing, is kept with the records (IndexRecords.Stand) as rank x 20 and
-- 21 more where it is his own. It moves only as the last of its items is marked, so a walk the UI's going cuts short is
-- walked again from its start. A trader met for the first time stands at UNKNOWN, the rank of a trader not known: its items
-- were priced at that while its first read ran, and its own rank stands only as the read ends. Where no trader has a
-- standing (nothing was kept, or every record went) no item has a record either, and each takes the one it has now.
--
--   IndexReach.Waits() -> true or false    whether items are still to be marked, for a new outside table or a trader moved far
--   IndexReach.Step() -> done              one piece of that walk: some items held to the outside set, the next far trader
--                                          found, one of its lists of items read, or one item marked; true where none is left
--   IndexReach.Tell() -> text              what was walked since the last Tell, in words
local GM = GuildMarket
local Items = GM.Items
local Outside = GM.Outside
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local Records = GM.IndexRecords

local Reach = {}

local FAR, RANKS, UNKNOWN = 5, 21, 10
local LOOKED = 20                              -- the items a piece holds to the outside set
local floor, abs = math.floor, math.abs
local weighedOwn = select(6, TraderTable.Arrays())      -- by trader: 1 where its items are weighed as his own guild's

-- The walk under way: the trader (0 none), the standing found, when it was read, its list in hand and the place in it.
local at, to, readAt, list, items, n, i = 0, 0, 0, 0, {}, 0, 0
-- The outside set being walked for, and the last item held to it.
local set, item = nil, 0
-- Since the last Tell: traders walked for their rank, the least and most twentieths moved; for his guilds; items marked; and
-- items marked for an outside table, nil where none came.
local far, least, most, his, marked, outside = 0, 0, 0, 0, 0, nil

local function RankOf(trader)
  return floor(TraderTable.Rank(trader) * 20 + 0.5)
end

-- Whether the trader moved far; its standing now, by how many twentieths, whether it became or stopped being his.
local function Far(trader)
  local rank, own = RankOf(trader), TraderTable.His(trader)
  local was = Records.Stand(trader)
  if not was then                             -- (met for the first time)
    was = UNKNOWN + RANKS * (weighedOwn[trader] or 0)
    Records.Stand(trader, was)
  end
  local wasOwn = floor(was / RANKS)
  own = own or wasOwn                         -- (not settled yet whether it is his: nothing is said of it)
  local moved = abs(rank - was % RANKS)
  return moved >= FAR or own ~= wasOwn, rank + RANKS * own, moved, own ~= wasOwn
end

function Reach.Waits()
  local moves = Outside.Moves() ~= nil
  if not Records.AnyStand() then
    for trader = 1, Traders.Count() do
      Records.Stand(trader, RankOf(trader) + RANKS * (weighedOwn[trader] or 0))
    end
    return moves
  end
  for trader = 1, Traders.Count() do
    if Far(trader) then
      return true
    end
  end
  return moves
end

local function ReadsMoved(which)
  for kind = 1, Items.Kinds(which) do
    if Outside.Moved((Items.Kind(kind))) then
      return true
    end
  end
  return false
end

-- Some items held to the outside set; past the last, the set goes. (Another set, or the same read back by another UI load,
-- begins the walk again.)
local function Look()
  if Outside.Moves() ~= set then
    set, item, outside = Outside.Moves(), 0, outside or 0
  end
  local last = math.min(item + LOOKED, Items.Count())
  for which = item + 1, last do
    if ReadsMoved(which) and Records.Moved(which) then
      outside = outside + 1
    end
  end
  item = last
  if last == Items.Count() then
    Outside.Marked()
    set = nil
  end
end

local function Begin()
  for trader = 1, Traders.Count() do
    local isFar, standing, moved, turned = Far(trader)
    if isFar then
      at, to, list, n, i, readAt = trader, standing, 0, 0, 0, select(2, Traders.Info(trader))
      if turned then
        his = his + 1
      else
        least, most, far = far > 0 and least < moved and least or moved, most > moved and most or moved, far + 1
      end
      return true
    end
  end
  return false
end

function Reach.Step()
  if at == 0 and Outside.Moves() then
    Look()
  elseif at == 0 then
    return not Begin()
  elseif select(2, Traders.Info(at)) ~= readAt then
    list, n, i, readAt = 0, 0, 0, select(2, Traders.Info(at))     -- (read again meanwhile: its lists are other ones)
  elseif i < n then
    i = i + 1
    marked = marked + (Records.Moved(items[i]) and 1 or 0)
  else
    list, i = list + 1, 0
    n = Traders.ItemsOf(at, list, items, 0) or 0
    if n == 0 then
      Records.Stand(at, to)
      at = 0
    end
  end
  return false
end

function Reach.Tell()
  local text = string.format("%.0f trader(s) moved %.0f or more of 20 places in rank (by %.0f to %.0f) and %.0f became or stopped "
    .. "being of his guilds: %.0f of the items they list marked", far, FAR, least, most, his, marked)
  if outside then
    text = string.format("%.0f item(s) with a kind whose outside figure moved marked, for a new outside table; ", outside) .. text
  end
  far, least, most, his, marked, outside = 0, 0, 0, 0, 0, nil
  return text
end

GM.Saved.Part("indexReach", function()
  return true
end, function()
  at = 0
end)

GM.IndexReach = Reach
