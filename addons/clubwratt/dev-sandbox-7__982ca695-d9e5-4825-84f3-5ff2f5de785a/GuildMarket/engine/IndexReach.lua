-- IndexReach: when a move of something items share reaches those that read it: a new outside table, and a trader.
--
-- A NEW OUTSIDE TABLE comes with the set of the ids whose figures moved (facts/Outside). Every item is looked at once, and
-- one with a kind of such an id is marked; the set goes in the step that marks the last, so a walk the UI's going cuts short
-- is walked again from its start. engine/Index has the walk done before it judges any record, and begins it at the
-- Market's first need: until then the set, saved with the copy, stands for the marks.
--
-- A TRADER. A listing weighs its trader's reach (facts/TraderTable), so every read moves
-- the figures of thousands of items a little, and nearly always no price. Such a move marks nothing: it reaches the order
-- the Market keeps when the item is next made, within a day, as the clock's own drift does, and a figure shown is made
-- fresh in any case. A move this file calls far marks the items at once: the reach moved by FAR twentieths or more since
-- the trader's items were last marked, or the trader became one of the player's own guilds' or stopped being one (its
-- listings and goings are then weighed by another rule).
-- So does a whole read after LONG: a listing's weight fades with the days it was not seen (engine/rule/Price), and one found
-- standing again has that part of it back. LONG is where that part passes a quarter of the weight, as FAR is a quarter of
-- the scale. It is noted as the read ends, for this UI load: a walk the UI's going cuts short leaves the rest to their day.
--
-- FAR is 5 of the scale's 20: measured over 14 groups of reads on the owner's world, while a listing weighed its trader's
-- rank (in the same twentieths), the lists it leaves miss 9 of 5,040 deal rows once the work has settled, for 42% of the
-- makings of marking every move; 3 and 4 cost more and find no more.
--
-- What a trader's items were last marked at, its standing, is kept with the records (IndexRecords.Stand) as reach x 20 and
-- 21 more where it is his own. It moves only as the last of its items is marked, so a walk the UI's going cuts short is
-- walked again from its start. A trader met for the first time stands at UNKNOWN, the reach of a trader not known: its items
-- were priced at that while its first read ran, and its own stands only as the read ends. Where no trader has a
-- standing (nothing was kept, or every record went) no item has a record either, and each takes the one it has now.
--
--   IndexReach.Waits() -> true or false    whether items are still to be marked, for a new outside table or a trader moved far
--   IndexReach.Step() -> done              one piece of that walk: some items held to the outside set, the next far trader
--                                          found, one of its lists of items read, or one item marked; true where none is left
local GM = GuildMarket
local Items = GM.Items
local Outside = GM.Outside
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local Records = GM.IndexRecords

local Reach = {}

local FAR, STEPS, UNKNOWN = 5, 21, 10
local LONG = math.log(4 / 3)                   -- days unseen x the trader's turnover: e^-LONG is three quarters
local turnover = select(2, TraderTable.Arrays())
local seenAgain = {}                           -- by trader: true where its last whole read came after LONG
local LOOKED = 20                              -- the items a piece holds to the outside set
local floor, abs = math.floor, math.abs
local weighedOwn = select(6, TraderTable.Arrays())      -- by trader: 1 where its items are weighed as his own guild's

-- The walk under way: the trader (0 none), the standing found, when it was read, its list in hand and the place in it.
local at, to, readAt, list, items, n, i = 0, 0, 0, 0, {}, 0, 0
-- The outside set being walked for, and the last item held to it.
local set, item = nil, 0

local function ReachOf(trader)
  return floor(TraderTable.Reach(trader) * 20 + 0.5)
end

-- Whether the trader moved far; its standing now.
local function Far(trader)
  local reach, own = ReachOf(trader), TraderTable.His(trader)
  local was = Records.Stand(trader)
  if not was then                             -- (met for the first time)
    was = UNKNOWN + STEPS * (weighedOwn[trader] or 0)
    Records.Stand(trader, was)
  end
  local wasOwn = floor(was / STEPS)
  own = own or wasOwn                         -- (not settled yet whether it is his: nothing is said of it)
  return abs(reach - was % STEPS) >= FAR or own ~= wasOwn or seenAgain[trader] == true, reach + STEPS * own
end

function Reach.Waits()
  local moves = Outside.Moves() ~= nil
  if not Records.AnyStand() then             -- (every record is due: a walk under way has nothing left to say)
    at = 0
    for trader = 1, Traders.Count() do
      Records.Stand(trader, ReachOf(trader) + STEPS * (weighedOwn[trader] or 0))
      seenAgain[trader] = nil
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
    set, item = Outside.Moves(), 0
  end
  local last = math.min(item + LOOKED, Items.Count())
  for which = item + 1, last do
    if ReadsMoved(which) then
      Records.Moved(which)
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
    local isFar, standing = Far(trader)
    if isFar then
      at, to, list, n, i, readAt = trader, standing, 0, 0, 0, select(2, Traders.Info(trader))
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
    Records.Moved(items[i])
  else
    list, i = list + 1, 0
    n = Traders.ItemsOf(at, list, items, 0) or 0
    if n == 0 then
      Records.Stand(at, to)
      seenAgain[at], at = nil, 0
    end
  end
  return false
end

GM.Signal.On("read ended", function(guildId, whole)
  local trader = whole and Traders.Number(guildId)
  if trader and Traders.Lines(trader) > 0 then
    local _, window = Traders.Line(trader, 1)
    if window / 24 * (turnover[trader] or (TraderTable.Shared())) >= LONG then
      seenAgain[trader] = true
    end
  end
end)

GM.Saved.Part("indexReach", function()
  return true
end, function()
  at = 0
  for trader in pairs(seenAgain) do
    seenAgain[trader] = nil
  end
end)

GM.IndexReach = Reach
