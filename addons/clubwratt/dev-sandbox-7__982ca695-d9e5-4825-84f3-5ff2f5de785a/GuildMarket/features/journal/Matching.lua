-- Matching: the player's own sales matched to his own purchases, an item at a time. It is an estimate: he also
-- sells what he farmed and uses what he bought. The rule, for one item:
--   a sale       takes units from his purchases of the item made at or before its minute, oldest purchase first,
--                as many as it sold and they have left. Its cost is what it took at each purchase's price for one,
--                its covered net the share of its net (Deal.Net) its covered units are, its profit that less the
--                cost. A sale nothing covers is a plain sale: no cost, no profit
--   a listing    of his standing ones, in the order put up, is given the units of the newest purchase made by then
--                whose units not yet given are exactly its units (a stack bought and listed whole); else units of
--                the purchases made by then, oldest first
--   a write-off  where what he holds of the item is known, the units neither sold nor given to a listing beyond
--                what he holds are written off oldest first (gone from his hands some way the journal never sees).
--                A unit given to a listing is never written off
--   a purchase   is Resold where every unit not gone is sold, Gone where none was sold and every unit is gone,
--                Listed where every unit left is given to listings, Listed in part where some are, else Not listed;
--                its cost and profit are those of its units resold
-- The order the records were added in never matters: an item's records are put in order by what they hold (the
-- minute, purchases before sales, then the price, units, guild, kind and Fair Price), so two records that differ
-- in nothing are the only ones whose results may swap.
--
--   Matching.New() -> M             a holder for one reading: arrays by slot, filled by Add, results by Step
--   Matching.Add(M, sort, guildId, item, kind, units, price, time, fair) -> slot
--                                   one trade (sort Matching.BOUGHT 1 or SOLD 2; price for the whole; fair the
--                                   Fair Price for one kept with it, 0 none)
--   Matching.List(M, item, units, put)   one of his standing listings of the item, put up at `put`
--   Matching.Step(M, keep, held, deadlineMs) -> finished
--                                   matches items until Clock.Ms() reaches the deadline (one item at least);
--                                   keep is the share a sale leaves after fees (Deal.Net's); held(item) -> the
--                                   units he holds now, or nil where not known (held itself may be nil)
--   Matching.STATE                  NOT_LISTED 1, PART 2, LISTED 3, RESOLD 4, GONE 5 (purchases), SOLD 6,
--                                   FLIPPED 7 (sales): also the State column's order
--
-- M.n, and by slot the record: M.sort, guild, item, kind, units, price, time, fair; the results: M.state, left (a
-- purchase's units not sold), given (its units given to listings), gone (written off), covered (a sale's units a
-- purchase covers), cost, profit (a sale's covered units; a purchase's units resold; 0 none), net (a sale's after
-- fees). M.matched is true once every item is matched. Nothing is kept between holders.
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Deal = GM.Deal

local Matching = {}

local BOUGHT, SOLD = 1, 2
Matching.BOUGHT, Matching.SOLD = BOUGHT, SOLD
local NOT_LISTED, PART, LISTED, RESOLD, GONE, PLAIN, FLIPPED = 1, 2, 3, 4, 5, 6, 7
Matching.STATE = { NOT_LISTED = NOT_LISTED, PART = PART, LISTED = LISTED, RESOLD = RESOLD, GONE = GONE,
  SOLD = PLAIN, FLIPPED = FLIPPED }

local FIELDS = { "sort", "guild", "item", "kind", "units", "price", "time", "fair", "after",
  "state", "left", "given", "gone", "covered", "cost", "profit", "net" }

local min, max, sort = math.min, math.max, table.sort
local Round = Text.Round

-- Scratch of one item's matching, emptied in place: its records in order, its purchases in order with what their
-- resold units cost and made, its listings in order.
local list, listLength = {}, 0
local bought, spent, made = {}, {}, {}
local listed, listedLength = {}, 0
local cur = nil

function Matching.New()
  local M = { n = 0, items = {}, itemCount = 0, head = {}, at = 0, matched = false,
    lItem = {}, lUnits = {}, lPut = {}, lAfter = {}, ln = 0, lHead = {} }
  for i = 1, #FIELDS do
    M[FIELDS[i]] = {}
  end
  return M
end

function Matching.Add(M, sort, guildId, item, kind, units, price, time, fair)
  local slot = M.n + 1
  M.n = slot
  M.sort[slot], M.guild[slot], M.item[slot], M.kind[slot] = sort, guildId, item, kind
  M.units[slot], M.price[slot], M.time[slot], M.fair[slot] = units, price, time, fair or 0
  M.state[slot], M.left[slot], M.given[slot], M.gone[slot] = 0, 0, 0, 0
  M.covered[slot], M.cost[slot], M.profit[slot], M.net[slot] = 0, 0, 0, 0
  local head = M.head[item]
  if head == nil then
    M.itemCount = M.itemCount + 1
    M.items[M.itemCount] = item
  end
  M.after[slot] = head or 0
  M.head[item] = slot
  return slot
end

function Matching.List(M, item, units, put)
  local l = M.ln + 1
  M.ln = l
  M.lItem[l], M.lUnits[l], M.lPut[l] = item, units, put
  M.lAfter[l] = M.lHead[item] or 0
  M.lHead[item] = l
end

-- Records in order by what they hold; the slot only between records that hold the same.
local function Before(a, b)
  local M = cur
  local x, y = M.time[a], M.time[b]
  if x ~= y then return x < y end
  x, y = M.sort[a], M.sort[b]
  if x ~= y then return x < y end
  x, y = M.price[a], M.price[b]
  if x ~= y then return x < y end
  x, y = M.units[a], M.units[b]
  if x ~= y then return x < y end
  x, y = M.guild[a], M.guild[b]
  if x ~= y then return x < y end
  x, y = M.kind[a], M.kind[b]
  if x ~= y then return x < y end
  x, y = M.fair[a], M.fair[b]
  if x ~= y then return x < y end
  return a < b
end

local function ListedBefore(a, b)
  local M = cur
  local x, y = M.lPut[a], M.lPut[b]
  if x ~= y then return x < y end
  x, y = M.lUnits[a], M.lUnits[b]
  if x ~= y then return x < y end
  return a < b
end

local function Gather(first, after, into, length)
  local n = 0
  local at = first or 0
  while at ~= 0 do
    n = n + 1
    into[n] = at
    at = after[at]
  end
  for i = n + 1, length do
    into[i] = nil
  end
  return n
end

-- A sale takes units of the purchases open to it, oldest first; returns the head of the purchases with units left.
local function Sell(M, s, np, head, keep)
  local units, left = M.units, M.left
  local net = Deal.Net(M.price[s], keep)
  M.net[s] = net
  local want, took, cost = units[s], 0, 0
  while want > 0 and head <= np do
    local p = bought[head]
    local take = min(want, left[p])
    if take > 0 then
      left[p], want, took = left[p] - take, want - take, took + take
      local part = M.price[p] * take / units[p]
      cost = cost + part
      spent[head] = spent[head] + part
      made[head] = made[head] + net * take / units[s]
    end
    if left[p] <= 0 then
      head = head + 1
    end
  end
  if took > 0 then
    M.covered[s], M.cost[s], M.state[s] = took, Round(cost), FLIPPED
    local coveredNet = took >= units[s] and net or Round(net * took / units[s])
    M.profit[s] = coveredNet - M.cost[s]
  else
    M.state[s] = PLAIN
  end
  return head
end

-- His listings of the item, in the order put up, given units of the purchases made by then.
local function List(M, item, np)
  local left, given, time = M.left, M.given, M.time
  cur = M
  local ln = Gather(M.lHead[item], M.lAfter, listed, listedLength)
  listedLength = ln
  sort(listed, ListedBefore)
  local head, open = 1, 0
  for i = 1, ln do
    local l = listed[i]
    local put, want = M.lPut[l], M.lUnits[l]
    while open < np and time[bought[open + 1]] <= put do
      open = open + 1
    end
    local at = open
    while want > 0 and at >= head do
      local p = bought[at]
      if left[p] - given[p] == want then
        given[p], want = left[p], 0
      end
      at = at - 1
    end
    while want > 0 and head <= open do
      local p = bought[head]
      local give = min(want, left[p] - given[p])
      if give > 0 then
        given[p], want = given[p] + give, want - give
      end
      if given[p] >= left[p] then
        head = head + 1
      end
    end
  end
end

local function WriteOff(M, item, np, held)
  local left, given, gone = M.left, M.given, M.gone
  local spare = 0
  for i = 1, np do
    spare = spare + left[bought[i]] - given[bought[i]]
  end
  local have = spare > 0 and held and held(item) or nil
  if type(have) ~= "number" then
    return
  end
  local surplus = spare - max(0, have)
  for i = 1, np do
    if surplus <= 0 then
      return
    end
    local p = bought[i]
    local off = min(surplus, left[p] - given[p])
    if off > 0 then
      gone[p], surplus = off, surplus - off
    end
  end
end

local function Settle(M, np)
  for i = 1, np do
    local p = bought[i]
    local left, gone, given, units = M.left[p], M.gone[p], M.given[p], M.units[p]
    local keptUnits = left - gone
    if left <= 0 or keptUnits <= 0 and left < units then
      M.state[p] = RESOLD
    elseif keptUnits <= 0 then
      M.state[p] = GONE
    elseif given >= keptUnits then
      M.state[p] = LISTED
    elseif given > 0 then
      M.state[p] = PART
    else
      M.state[p] = NOT_LISTED
    end
    if left < units then
      M.cost[p] = Round(spent[i])
      M.profit[p] = Round(made[i]) - M.cost[p]
    end
  end
end

local function MatchItem(M, item, keep, held)
  cur = M
  local n = Gather(M.head[item], M.after, list, listLength)
  listLength = n
  sort(list, Before)
  local np, head = 0, 1
  for i = 1, n do
    local s = list[i]
    if M.sort[s] == BOUGHT then
      np = np + 1
      bought[np], spent[np], made[np] = s, 0, 0
      M.left[s] = M.units[s]
    else
      head = Sell(M, s, np, head, keep)
    end
  end
  List(M, item, np)
  WriteOff(M, item, np, held)
  Settle(M, np)
  cur = nil
end

function Matching.Step(M, keep, held, deadlineMs)
  while M.at < M.itemCount do
    M.at = M.at + 1
    MatchItem(M, M.items[M.at], keep, held)
    if Clock.Ms() >= deadlineMs then
      break
    end
  end
  if M.at >= M.itemCount then
    M.matched = true
    return true
  end
  return false
end

GM.Matching = Matching
