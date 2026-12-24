-- Sales: the sales of the player's guilds, by item: every sale single, its time to the minute, for the 28 days
-- kept; the day sums an earlier build left; and each guild's coverage of the game's event ids.
--
--   Sales.Add(item, kind, guildId, quantity, price, time, own) -> true or false
--                                   adds one sale: the item's kind sold, the guild, the quantity, the price of
--                                   the whole quantity, when (seconds since 1970, kept to the minute), and
--                                   whether the player was the seller. Refused (false): a quantity outside 1 to
--                                   8,099, a price outside 1 to 5,904,899,999, a kind outside 1 to 8,099, a
--                                   forty-fifth guild; a refusal is written once a field in the log's `facts` area
--                                   with its value. A purchase by the player is no sale: it is not handed in
--   Sales.Open(item) -> n           how many single sales; the cursor is the module's, good for this step
--   Sales.Read(i) -> kind, guildId, quantity, price, time, own
--   Sales.OpenSums(item) -> n       how many day sums (a second cursor)
--   Sales.ReadSum(i) -> kind, guildId, sales, units, gold, day
--                                   the sales of one kind in one guild on one day: how many, their units, their
--                                   gold, and the day (its first second)
--   Sales.Cover(guildId, lowId, highId)   notes that the guild's events of those ids were read (ids from 0 to 2^53)
--   Sales.Covered(guildId, eventId)       whether an event id lies in what was read
--   Sales.Ranges(guildId, out) -> n       the ranges read, as low and high ids in `out`, lowest first
--   Sales.Guilds(out) -> n                fills `out` with the ids of the guilds whose sales are kept, by their
--                                         small numbers (the player's guilds whose history was read)
--   Sales.Guild(guildId) -> slot          the guild's small number in the records (made where new; nothing
--                                         when 44 guilds are held)
--   Sales.Moves() -> n               how many times Sales.Move or MoveSums moved any, this UI load
--   Sales.Move(from, into, raise, most) -> moved, left
--   Sales.MoveSums(from, into, raise, most) -> moved, left
--                                   an item fold's parts: move up to `most` records of one item to another,
--                                   kinds raised by `raise`, adding before removing, in this one step
--   Sales.Retain(now)               sets what merges shed: a sale or a sum over 28 days old at `now` (the rule
--                                   reads sales back 28 days, the history reader asks the game for 28 days);
--                                   nil: nothing
--   Sales.Store(), Sales.SumStore() the two Runs stores, for upkeep's merges
--
-- Add and the moves note the item for "item touched"; the caller ends its step with Saved.Flush.
--
-- A sale stays single, its time to the minute, until it is shed at 28 days. The day sums are what builds up to
-- 0.1.79 made of an item's sales past 7 days; nothing makes one now. They are read, moved by an item fold and shed
-- at 28 days as before, so his saved data holds none once its newest is 28 days old. What is here only for them,
-- to go once none is left: the store `sums` (its Saved.Part, Store and Flush), OpenSums, ReadSum, MoveSums,
-- SumStore, WriteSum, KeepSum and the sums' half of Held and Texts.
--
-- A signal, so that sums kept over every item's sales (engine/GuildSales) change by what changed and nothing more:
--   Sales.ADDED   "sale added" (item, guildId, price, time, own, kind, quantity): a single sale kept by Add, its time
--                 as kept (to the minute), whether the player was its seller, its kind and units
-- The moves of a fold change no guild's sales and say nothing. What the merges shed is told by Sales.Shed:
--   Sales.Shed() -> count, merging  a number that rises with every record the merges of the two stores leave out, in
--                                   the step that takes it from what a reader sees, and with a forget; and whether a
--                                   merge of either is under way, which may leave out more
--   Sales.MERGED                    "sales merged": a merge of either has ended, and what it leaves out is left out
--
-- What is saved in the world:
--   sales   a `Runs` store by item of 14-byte records: kind 2 digits, guild slot plus 45 for an own sale 1,
--           quantity 2, price 5, time 4 (minutes since 2026)
--   sums    a `Runs` store by item of 16-byte records: kind 2, guild slot 1, day 2 (days since 2026), sales 2,
--           units 3, gold 6 (an earlier build's; nothing is added but by MoveSums)
--   guilds  a list by slot of { id, cov }: the guild's id, and its coverage, a list of texts of at most 99 ranges
--           each, lowest ids first, a range 18 bytes: its low id and its high id in 9 digits each. At most 400
--           ranges (a console showed one guild's history held in 172), the lowest joined past that
local GM = GuildMarket
local Log = GM.Log
local Signal = GM.Signal
local Digits = GM.Digits
local Runs = GM.Runs
local Saved = GM.Saved

local Sales = {}

Sales.ADDED, Sales.MERGED = "sale added", "sales merged"
Signal.Declare(Sales.ADDED)
Signal.Declare(Sales.MERGED)

local Get1, Get2, Get3, Get4, Get5, Put = Digits.Get1, Digits.Get2, Digits.Get3, Digits.Get4, Digits.Get5, Digits.Put
local floor = math.floor
local EPOCH = Saved.EPOCH

local SALE_WIDTH, SUM_WIDTH = 14, 16
local OWN = 45                -- added to the guild's slot in a record of the player's own sale
local GUILDS_MOST = 44
local RANGES_MOST = 400
local TEXT_RANGES = 99       -- ranges in one text of coverage: 1,782 bytes
local HIGH = 90 ^ 5          -- an event id is written as its quotient by this in 4 digits and its rest in 5
local ID_MOST = 2 ^ 53        -- the game's event ids are whole numbers of 53 bits
local KEPT_DAYS = 28

local S, U = nil, nil         -- the stores of singles and of sums
local guilds = nil            -- world.guilds
local slotOf = {}             -- guild id -> slot
local ranges = {}             -- slot -> the coverage as numbers: low, high, low, high ...; its `n` is how many numbers
local saleCut, dayCut = 0, 0  -- what the merges shed under
local shed = 0                -- records the merges left out

local function KeepSale(text, at)
  return Get4(text, at + 10) >= saleCut
end

local function KeepSum(text, at)
  return Get2(text, at + 3) >= dayCut
end

local function Count()
  shed = shed + 1
end

local function Folded(_, last)
  if last then
    Signal.Emit(Sales.MERGED)
  end
end

local function Id(text, at)
  return Get4(text, at) * HIGH + Get5(text, at + 4)
end

local function Coverage(slot)
  local list = ranges[slot]
  if not list then
    list = { n = 0 }
    local cov = guilds[slot].cov
    for t = 1, type(cov) == "table" and #cov or 0 do
      local text = cov[t]
      for at = 1, #text, 18 do
        list[list.n + 1], list[list.n + 2] = Id(text, at), Id(text, at + 9)
        list.n = list.n + 2
      end
    end
    ranges[slot] = list
  end
  return list
end

Saved.Part("sales", function(world)
  if world.guilds ~= nil and type(world.guilds) ~= "table" then
    return false
  end
  for _, guild in pairs(world.guilds or {}) do
    if type(guild) ~= "table" or type(guild.id) ~= "number" or (guild.cov ~= nil and type(guild.cov) ~= "table") then
      return false
    end
  end
  return (world.sales == nil or Runs.Valid(world.sales)) and (world.sums == nil or Runs.Valid(world.sums))
end, function(world)
  S = Runs.Attach(world, "sales", SALE_WIDTH)
  U = Runs.Attach(world, "sums", SUM_WIDTH)
  S.shed, U.shed = Count, Count
  S.folded, U.folded = Folded, Folded
  world.guilds = world.guilds or {}
  guilds = world.guilds
  slotOf, ranges = {}, {}
  local slot = 1
  while guilds[slot] do
    slotOf[guilds[slot].id] = slot
    slot = slot + 1
  end
  Sales.Retain(nil)
  Saved.Store("sales", S, Sales.Retain)
  Saved.Store("sums", U, Sales.Retain)
end, function()
  Runs.Flush(S)
  Runs.Flush(U)
end)

function Sales.Store()
  return S
end

function Sales.Shed()
  return shed + S.emptied + U.emptied, Runs.Merging(S) or Runs.Merging(U)
end

function Sales.SumStore()
  return U
end

function Sales.Guild(guildId)
  local slot = slotOf[guildId]
  if slot then
    return slot
  end
  slot = #guilds + 1
  if slot > GUILDS_MOST then
    return nil
  end
  guilds[slot] = { id = guildId, cov = {} }
  slotOf[guildId] = slot
  return slot
end

local function WriteSale(item, kind, slotAndOwn, quantity, price, minutes)
  local rec = S.rec
  Put(rec, 0, kind, 2)
  Put(rec, 2, slotAndOwn, 1)
  Put(rec, 3, quantity, 2)
  Put(rec, 5, price, 5)
  Put(rec, 10, minutes, 4)
  Runs.Add(S, item)
end

local function WriteSum(item, kind, slot, day, sales, units, gold)
  local rec = U.rec
  Put(rec, 0, kind, 2)
  Put(rec, 2, slot, 1)
  Put(rec, 3, day, 2)
  Put(rec, 5, sales, 2)
  Put(rec, 7, units, 3)
  Put(rec, 10, gold, 6)
  Runs.Add(U, item)
end

-- Refuses a sale: false, and the log told once for each field.
local function Refuse(field, value)
  Log.Once("sale " .. field, "facts A01", "a sale was refused: its %s %s has no place in the record", field, tostring(value))
  return false
end

function Sales.Add(item, kind, guildId, quantity, price, time, own)
  if not (Digits.Fits(quantity, 2) and quantity >= 1) then
    return Refuse("quantity", quantity)
  elseif not (Digits.Fits(price, 5) and price >= 1) then
    return Refuse("price", price)
  elseif not (Digits.Fits(kind, 2) and kind >= 1) then
    return Refuse("kind", kind)
  end
  local minutes = Saved.Minutes(time)
  if not Digits.Fits(minutes, 4) then
    return Refuse("minute", minutes)
  end
  local slot = Sales.Guild(guildId)
  if not slot then
    return Refuse("guild (a forty-fifth)", guildId)
  end
  WriteSale(item, kind, slot + (own and OWN or 0), quantity, price, minutes)
  Saved.Touch(item)
  Signal.Emit(Sales.ADDED, item, guildId, price, EPOCH + minutes * 60, own and true or false, kind, quantity)
  return true
end

function Sales.Open(item)
  return Runs.Open(S, item)
end

function Sales.Read(i)
  local text, at = Runs.At(S, i)
  local slot = Get1(text, at + 2)
  local own = slot >= OWN
  if own then
    slot = slot - OWN
  end
  return Get2(text, at), guilds[slot].id, Get2(text, at + 3), Get5(text, at + 5), EPOCH + Get4(text, at + 10) * 60, own
end

function Sales.OpenSums(item)
  return Runs.Open(U, item)
end

function Sales.ReadSum(i)
  local text, at = Runs.At(U, i)
  return Get2(text, at), guilds[Get1(text, at + 2)].id, Get2(text, at + 5), Get3(text, at + 7),
    Digits.Get(text, at + 10, 6), EPOCH + Get2(text, at + 3) * 86400
end

local moves = 0                -- how many times sales moved from one item to another (Items' folds)

function Sales.Moves()
  return moves
end

function Sales.Move(from, into, raise, most)
  local n = Runs.Open(S, from)
  local moved = n < most and n or most
  for i = 1, moved do
    local text, at = Runs.At(S, i)
    WriteSale(into, Get2(text, at) + raise, Get1(text, at + 2), Get2(text, at + 3), Get5(text, at + 5),
      Get4(text, at + 10))
    Runs.Remove(S, i)
  end
  if moved > 0 then
    moves = moves + 1
    Saved.Touch(from)
    Saved.Touch(into)
  end
  return moved, n - moved
end

function Sales.Guilds(out)
  local n = 0
  while guilds[n + 1] do
    n = n + 1
    out[n] = guilds[n].id
  end
  return n
end

function Sales.MoveSums(from, into, raise, most)
  local n = Runs.Open(U, from)
  local moved = n < most and n or most
  for i = 1, moved do
    local text, at = Runs.At(U, i)
    WriteSum(into, Get2(text, at) + raise, Get1(text, at + 2), Get2(text, at + 3), Get2(text, at + 5),
      Get3(text, at + 7), Digits.Get(text, at + 10, 6))
    Runs.Remove(U, i)
  end
  if moved > 0 then
    moves = moves + 1
    Saved.Touch(from)
    Saved.Touch(into)
  end
  return moved, n - moved
end

function Sales.Retain(now)
  if now then
    saleCut, dayCut = Saved.Minutes(now - KEPT_DAYS * 86400), Saved.Days(now) - KEPT_DAYS
    S.keep, U.keep = KeepSale, KeepSum
  else
    S.keep, U.keep = nil, nil
  end
end

local buf = {}

-- Joins the ranges that overlap or touch, and past 400 the lowest with what lies between them (dropped, their events, which
-- the game still holds, would be read and added again once there is room), and saves the coverage as texts.
local function Settle(slot, list)
  local n = 0
  for at = 1, list.n, 2 do
    if n > 0 and list[at] <= list[n] + 1 then
      if list[at + 1] > list[n] then
        list[n] = list[at + 1]
      end
    else
      list[n + 1], list[n + 2] = list[at], list[at + 1]
      n = n + 2
    end
  end
  local over = n - RANGES_MOST * 2
  if over > 0 then
    local low = list[1]
    for at = 2, n - over do
      list[at] = list[at + over]
    end
    list[1] = low
    n = n - over
  end
  for at = n + 1, list.n do
    list[at] = nil
  end
  list.n = n
  local cov, texts = guilds[slot].cov or {}, 0
  guilds[slot].cov = cov
  for first = 1, n, TEXT_RANGES * 2 do
    local last, b = first + TEXT_RANGES * 2 - 1, 0
    if last > n then
      last = n
    end
    for at = first, last do
      local id = list[at]
      local high = floor(id / HIGH)
      b = Put(buf, b, high, 4)
      b = Put(buf, b, id - high * HIGH, 5)
    end
    texts = texts + 1
    cov[texts] = Digits.Text(buf, 1, b)
  end
  for t = texts + 1, #cov do
    cov[t] = nil
  end
end

function Sales.Cover(guildId, lowId, highId)
  local slot = Sales.Guild(guildId)
  if not slot or highId < lowId or lowId < 0 or highId > ID_MOST then
    return
  end
  local list = Coverage(slot)
  local at = list.n + 1         -- the new range goes in before the first range that begins above it
  while at > 1 and list[at - 2] > lowId do
    list[at], list[at + 1] = list[at - 2], list[at - 1]
    at = at - 2
  end
  list[at], list[at + 1] = lowId, highId
  list.n = list.n + 2
  Settle(slot, list)
end

function Sales.Covered(guildId, eventId)
  local slot = slotOf[guildId]
  if not slot then
    return false
  end
  local list = Coverage(slot)
  local lo, hi = 1, list.n / 2           -- the ranges by number; the last whose low id is at or below eventId
  while lo <= hi do
    local mid = floor((lo + hi) / 2)
    if list[mid * 2 - 1] <= eventId then
      lo = mid + 1
    else
      hi = mid - 1
    end
  end
  return hi >= 1 and eventId <= list[hi * 2]
end

function Sales.Ranges(guildId, out)
  local slot = slotOf[guildId]
  if not slot then
    return 0
  end
  local list = Coverage(slot)
  for at = 1, list.n do
    out[at] = list[at]
  end
  return list.n / 2
end

GM.Sales = Sales
