-- Outside: the outside price table (TSC Price Fetcher's averages): the live table while that add-on is loaded and
-- has been found whole, else the copy kept in the saved tree. Facts never ask TSC: capture/Outside reads it
-- through game/Tsc, takes the copy and sets the live reader here.
--
--   Outside.Figure(itemId, quality) -> each, fits
--                        the outside price for one of the item at that quality (0 where the table has none), and
--                        1 where that figure is of this item at this quality, 0 where it is of another quality
--                        or of a mixed population: a figure that does not fit prices nothing and is shown as a
--                        mismatch. No garbage. `quality` nil (an item never seen): it fits only where the table keeps
--                        none of a quality above the lowest
--   Outside.Version()    a number that rises when the table changes
--   Outside.Pick(exact, whole, byQuality, own) -> each, fits
--                        the one rule every figure goes by: the quality's own figure (`exact`) fits; the item's
--                        over every quality (`whole`) fits only where the table keeps none by quality for the id
--                        (`byQuality` false) and the item does not go for its own quality (`own`, the game's answer
--                        kept in facts/Answers; none kept is no). Anything else is a mismatch: fits 0
--   Outside.SetLive(reader)   reader(itemId) -> found, q1, q2, q3, q4, q5, whole (false where none), as game/Tsc's
--                        Read; nothing: no live table, the copy answers
--   Outside.Live()       a live reader is set
--   Outside.Copy() -> items, date, at        the copy's ids, TSC's reference date and when it was taken; nothing
--                        where there is no copy
--   Outside.Begin(date, at)                  begins a new copy aside (a take); the copy held answers meanwhile
--   Outside.Add(itemId, q1, q2, q3, q4, q5, whole) -> added
--                        one id of the take, in rising id order (an id out of order is an error); an id with no
--                        figure is left out
--   Outside.Upto(itemId)                     the take has met every id of the new table's under `itemId`: those the held
--                        copy has there and the take has not are gone (Add says it too; for a walk over a stretch
--                        with nothing in it, so that no one step looks through a long one)
--   Outside.Finish() -> kept, moved          the take replaces the copy whole where it is sound: it holds at least
--                        one id and at least half the held copy's (a table cut short is not taken for a changed
--                        market). Otherwise the copy held stays. The take ends either way. `moved`: how many ids have
--                        other figures than in the copy it replaced; nothing where that is not known
--   Outside.Drop()       ends a take, keeping nothing of it
--   Outside.Moves()      the set of ids whose figures moved with the copy held, while the items they price are still
--                        to be marked (engine/IndexReach); nothing where none is
--   Outside.Moved(itemId) -> true or false   whether the id is in that set
--   Outside.Marked()     every item of the set is marked: it goes
--
-- WHAT A NEW TABLE MOVES. A price reads of the table the figures of its item's own ids and nothing of the table as a
-- whole (no date, age or count), so an item none of whose ids moved keeps its price. Each id of a take is held to the
-- copy it replaces, in one walk of both. An id moved where a figure a price can stand on is another, is new or is gone:
-- those by quality, and the one over every quality where the table keeps none by quality (beside those it is a
-- mismatch, which Pick lets price nothing; what is shown of it is read afresh, by Outside.Version).
-- The set is saved with the copy, in the step that puts it in, and goes in the step that marks the last item: a UI load
-- between the two finds it and marks from the start. Where there is nothing to compare with, or the set of the copy
-- before still waits, there is no set: the copy's figures are new as a whole (`since`), and every item is priced anew.
--
-- A quality reads its own triple: 0 and 1 the 1st (white), 2 to 4 their own, 5 and 6 the 5th (gold): TSC's
-- collector keeps sales by the game's quality, white to gold.
--
-- What is saved, at world.outside: { blocks, items, byq, date, at, since, moved }. `blocks`: texts of at most 300 digits, ids
-- rising; each record is the id's step from the record before (the whole id where it opens a block), a digit of
-- which figures follow (1, 2, 4, 8, 16 the qualities', 32 the item's), the item's figure, then each quality's (0
-- where it is the item's). A number is in digits of 45: a digit of 45 or more says another follows (its value less
-- 45), one under 45 ends it, low digits first. `byq` counts the ids with a figure by quality. `since` is when the
-- copies began that each say what moved from the one before: a word of the recipe the Market's records are made by
-- (engine/Index), so another `since` prices every item anew. `moved`: [k] = a text of SET_TEXT digits for the ids
-- (k - 1) x SET_IDS up, SET_BITS ids a digit, a bit set for one that moved; none where none did.
-- A copy of another shape is let go as the tree opens (one log line); a set of another shape is let go with a new `since`.
local GM = GuildMarket
local Log = GM.Log
local Digits = GM.Digits
local Saved = GM.Saved
local Answers = GM.Answers

local Outside = {}

local floor, find = math.floor, string.find
local Get1, Put = Digits.Get1, Digits.Put

local BLOCK_MOST = 300
local SET_BITS, SET_TEXT = 6, 250
local SET_IDS = SET_BITS * SET_TEXT
local POW = { 1, 2, 4, 8, 16 }
local COUNT = {}               -- by a record's digit of figures: how many numbers follow it
for mask = 0, 63 do
  local n = 0
  for bit = 0, 5 do
    n = n + floor(mask / 2 ^ bit) % 2
  end
  COUNT[mask] = n
end

local world = nil
local live = nil
local version = 0
local take = nil               -- the copy being taken (Outside.Begin); with a copy to compare with, where in it the walk stands and
                               -- the set of the ids moved so far

local function PutNumber(buf, n, value)
  while value >= 45 do
    n = Put(buf, n, 45 + value % 45, 1)
    value = floor(value / 45)
  end
  return Put(buf, n, value, 1)
end

-- The number at `at` and where the next begins.
local function GetNumber(text, at)
  local value, scale = 0, 1
  while true do
    local digit = Get1(text, at)
    at = at + 1
    if digit < 45 then
      return value + digit * scale, at
    end
    value, scale = value + (digit - 45) * scale, scale * 45
  end
end

local function SoundSet(set)
  if type(set) ~= "table" then
    return false
  end
  for k, text in pairs(set) do
    if type(k) ~= "number" or type(text) ~= "string" or #text ~= SET_TEXT then
      return false
    end
  end
  return true
end

local function Sound(copy)
  if type(copy) ~= "table" or type(copy.blocks) ~= "table" or type(copy.items) ~= "number"
      or type(copy.date) ~= "number" or type(copy.at) ~= "number" or #copy.blocks == 0 then
    return false
  end
  local before = -1
  for k = 1, #copy.blocks do
    local block = copy.blocks[k]
    if type(block) ~= "string" or #block == 0 or #block > GM.Text.LONGEST then
      return false
    end
    local first = GetNumber(block, 1)
    if first <= before then
      return false
    end
    before = first
  end
  return true
end

Saved.Part("outside", function()
  return true
end, function(w)
  world = w
  take = nil
  if w.outside ~= nil and not Sound(w.outside) then
    Log.Add("saved D01", "the copy of the outside table had another shape and is let go: it is taken again with TSC on")
    w.outside = nil
  end
  local copy = w.outside
  if copy and copy.moved ~= nil and not SoundSet(copy.moved) then
    copy.moved, copy.since = nil, copy.at
  end
  version = version + 1
end)

function Outside.Pick(exact, whole, byQuality, own)
  if exact then
    return exact, 1
  end
  if whole then
    return whole, (byQuality or own) and 0 or 1
  end
  return 0, 0
end

local function Index(quality)
  if type(quality) ~= "number" or quality < 1 then
    return 1
  end
  return quality > 5 and 5 or floor(quality)
end

-- The block of the copy an id's record would lie in: the last whose first id is not above it.
local function BlockOf(blocks, itemId)
  local low, high, found = 1, #blocks, nil
  while low <= high do
    local middle = floor((low + high) / 2)
    if GetNumber(blocks[middle], 1) <= itemId then
      found, low = middle, middle + 1
    else
      high = middle - 1
    end
  end
  return found
end

-- The id's figures off the copy: exact, whole, byQuality; false each where none. A record before the id's is
-- stepped over by finding the last digit of each of its numbers (a digit under 45: the bytes "#" to "O").
local function FromCopy(itemId, index)
  local copy = world and world.outside
  local k = copy and BlockOf(copy.blocks, itemId)
  if not k then
    return false, false, false
  end
  local block = copy.blocks[k]
  local at, id, length = 1, 0, #block
  while at <= length do
    local step
    step, at = GetNumber(block, at)
    id = id + step
    local mask = Get1(block, at)
    at = at + 1
    if id == itemId then
      local whole, exact = false, false
      if mask >= 32 then
        whole, at = GetNumber(block, at)
      end
      for q = 1, index do
        if floor(mask / POW[q]) % 2 == 1 then
          local value
          value, at = GetNumber(block, at)
          if q == index then
            exact = value == 0 and whole or value
          end
        end
      end
      return exact, whole, mask % 32 > 0, mask % 32 > 1
    elseif id > itemId then
      return false, false, false
    end
    for _ = 1, COUNT[mask] do
      at = (find(block, "[#-O]", at) or length) + 1
    end
  end
  return false, false, false
end

local function FromLive(itemId, index)
  local found, q1, q2, q3, q4, q5, whole = live(itemId)
  if not found then
    return false, false, false
  end
  local exact = (index == 1 and q1) or (index == 2 and q2) or (index == 3 and q3) or (index == 4 and q4)
    or (index == 5 and q5) or false
  return exact, whole or false, (q1 or q2 or q3 or q4 or q5) and true or false, (q2 or q3 or q4 or q5) and true or false
end

function Outside.Figure(itemId, quality)
  local index = Index(quality)
  local exact, whole, byQuality, several
  if live then
    exact, whole, byQuality, several = FromLive(itemId, index)
  else
    exact, whole, byQuality, several = FromCopy(itemId, index)
  end
  if quality == nil and several then
    return whole or exact or 0, 0         -- (which of its qualities is not said: none of them is known to be this one's)
  end
  if exact or not whole or byQuality then
    return Outside.Pick(exact, whole, byQuality, false)
  end
  return Outside.Pick(exact, whole, byQuality, Answers.Own(itemId))
end

function Outside.Version()
  return version
end

function Outside.SetLive(reader)
  if reader ~= live then
    live = reader
    version = version + 1
  end
end

function Outside.Live()
  return live ~= nil
end

function Outside.Copy()
  local copy = world and world.outside
  if not copy then
    return nil
  end
  return copy.items, copy.date, copy.at
end

function Outside.Moves()
  return world and world.outside and world.outside.moved
end

function Outside.Moved(itemId)
  local text = world.outside.moved[floor(itemId / SET_IDS) + 1]
  local place = itemId % SET_IDS
  return text ~= nil and floor(Get1(text, floor(place / SET_BITS) + 1) / 2 ^ (place % SET_BITS)) % 2 == 1
end

function Outside.Marked()
  world.outside.moved = nil
end

-- The held copy's next record, for the take to compare with: its id at take.id (nothing past the last), its figures in
-- `was` (the qualities' 1 to 5, the item's 6; false where none).
local was = {}
local function NextHeld(t)
  local blocks = t.held.blocks
  if t.from > #blocks[t.k] then
    t.k, t.from, t.id = t.k + 1, 1, 0
    if not blocks[t.k] then
      t.id = nil
      return
    end
  end
  local block, at, step = blocks[t.k], t.from, nil
  step, at = GetNumber(block, at)
  t.id = t.id + step
  local mask = Get1(block, at)
  at = at + 1
  was[6] = false
  if mask >= 32 then
    was[6], at = GetNumber(block, at)
  end
  for q = 1, 5 do
    was[q] = false
    if floor(mask / POW[q]) % 2 == 1 then
      local value
      value, at = GetNumber(block, at)
      was[q] = value == 0 and was[6] or value
    end
  end
  t.from = at
end

-- The bits gathered for one text of the set, written out where any is set.
local function EndText(t)
  if t.setK then
    local n = 0
    for place = 1, SET_TEXT do
      n = Put(t.setBuf, n, t.bits[place], 1)
    end
    t.set[t.setK] = Digits.Text(t.setBuf, 1, n)
  end
end

local function SetMoved(t, itemId)          -- (in rising id order)
  local k, place = floor(itemId / SET_IDS) + 1, itemId % SET_IDS
  if k ~= t.setK then
    EndText(t)
    t.setK = k
    for i = 1, SET_TEXT do
      t.bits[i] = 0
    end
  end
  local digit = floor(place / SET_BITS) + 1
  t.bits[digit] = t.bits[digit] + 2 ^ (place % SET_BITS)
  t.moved = t.moved + 1
end

function Outside.Begin(date, at)
  local held = world.outside
  take = { blocks = {}, buf = {}, n = 0, prev = -1, items = 0, byq = 0, date = date, at = at }
  if held and not held.moved then
    local t = take
    t.held, t.k, t.from, t.id, t.set, t.setBuf, t.bits, t.moved = held, 1, 1, 0, {}, {}, {}, 0
    NextHeld(t)
  end
end

function Outside.Upto(itemId)
  local t = take
  while t.id and t.id < itemId do
    SetMoved(t, t.id)
    NextHeld(t)
  end
end

-- One id of the take held to the copy it replaces.
local function Compare(t, itemId, q1, q2, q3, q4, q5, whole)
  Outside.Upto(itemId)
  if t.id ~= itemId then
    if t.held then
      SetMoved(t, itemId)
    end
    return
  end
  if was[1] ~= q1 or was[2] ~= q2 or was[3] ~= q3 or was[4] ~= q4 or was[5] ~= q5
      or was[6] ~= whole and not (q1 or q2 or q3 or q4 or q5) then
    SetMoved(t, itemId)
  end
  NextHeld(t)
end

local function PutRecord(buf, n, step, q1, q2, q3, q4, q5, whole)
  n = PutNumber(buf, n, step)
  local mask = (q1 and 1 or 0) + (q2 and 2 or 0) + (q3 and 4 or 0) + (q4 and 8 or 0) + (q5 and 16 or 0)
    + (whole and 32 or 0)
  n = Put(buf, n, mask, 1)
  if whole then n = PutNumber(buf, n, whole) end
  if q1 then n = PutNumber(buf, n, q1 == whole and 0 or q1) end
  if q2 then n = PutNumber(buf, n, q2 == whole and 0 or q2) end
  if q3 then n = PutNumber(buf, n, q3 == whole and 0 or q3) end
  if q4 then n = PutNumber(buf, n, q4 == whole and 0 or q4) end
  if q5 then n = PutNumber(buf, n, q5 == whole and 0 or q5) end
  return n
end

local function Figure(value)
  return type(value) == "number" and value >= 1 and floor(value + 0.5) or false
end

function Outside.Add(itemId, q1, q2, q3, q4, q5, whole)
  if itemId <= take.prev then
    error("Outside.Add: id " .. tostring(itemId) .. " after " .. tostring(take.prev) .. ": a take is in rising order")
  end
  q1, q2, q3, q4, q5, whole = Figure(q1), Figure(q2), Figure(q3), Figure(q4), Figure(q5), Figure(whole)
  if not (q1 or q2 or q3 or q4 or q5 or whole) then
    return false
  end
  local t = take
  local n = PutRecord(t.buf, t.n, t.n == 0 and itemId or itemId - t.prev, q1, q2, q3, q4, q5, whole)
  if n > BLOCK_MOST then
    t.blocks[#t.blocks + 1] = Digits.Text(t.buf, 1, t.n)
    n = PutRecord(t.buf, 0, itemId, q1, q2, q3, q4, q5, whole)
  end
  t.n, t.prev, t.items = n, itemId, t.items + 1
  Compare(t, itemId, q1, q2, q3, q4, q5, whole)
  if q1 or q2 or q3 or q4 or q5 then
    t.byq = t.byq + 1
  end
  return true
end

function Outside.Drop()
  take = nil
end

function Outside.Finish()
  local t = take
  Outside.Upto(math.huge)
  take = nil
  if t.n > 0 then
    t.blocks[#t.blocks + 1] = Digits.Text(t.buf, 1, t.n)
  end
  local held = world.outside
  local copy = { blocks = t.blocks, items = t.items, byq = t.byq, date = t.date, at = t.at, since = t.at }
  if t.items == 0 or held and held.items > t.items * 2 or not Sound(copy) then
    return false
  end
  if t.held then
    EndText(t)
    copy.since, copy.moved = held.since or held.at, t.moved > 0 and t.set or nil
  end
  world.outside = copy
  version = version + 1
  return true, t.moved
end

GM.Outside = Outside
