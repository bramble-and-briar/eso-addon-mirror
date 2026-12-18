-- Outside: the outside price table (TSC Price Fetcher's averages): the live table while that add-on is loaded and
-- has been found whole, else the copy kept in the saved tree. Facts never ask TSC: capture/Outside reads it
-- through game/Tsc, takes the copy and sets the live reader here.
--
--   Outside.Figure(itemId, quality) -> each, fits
--                        the outside price for one of the item at that quality (0 where the table has none), and
--                        1 where that figure is of this item at this quality, 0 where it is of another quality
--                        or of a mixed population: a figure that does not fit prices nothing and is shown as a
--                        mismatch. No garbage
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
--   Outside.Finish() -> kept                 the take replaces the copy whole where it is sound: it holds at least
--                        one id and at least half the held copy's (a table cut short is not taken for a changed
--                        market). Otherwise the copy held stays. The take ends either way
--   Outside.Drop()       ends a take, keeping nothing of it
--
-- A quality reads its own triple: 0 and 1 the 1st (white), 2 to 4 their own, 5 and 6 the 5th (gold): TSC's
-- collector keeps sales by the game's quality, white to gold.
--
-- What is saved, at world.outside: { blocks, items, byq, date, at }. `blocks`: texts of at most 300 digits, ids
-- rising; each record is the id's step from the record before (the whole id where it opens a block), a digit of
-- which figures follow (1, 2, 4, 8, 16 the qualities', 32 the item's), the item's figure, then each quality's (0
-- where it is the item's). A number is in digits of 45: a digit of 45 or more says another follows (its value less
-- 45), one under 45 ends it, low digits first. `byq` counts the ids with a figure by quality. A copy of another
-- shape is let go as the tree opens (one log line).
local GM = GuildMarket
local Log = GM.Log
local Digits = GM.Digits
local Saved = GM.Saved
local Answers = GM.Answers

local Outside = {}

local floor, find = math.floor, string.find
local Get1, Put = Digits.Get1, Digits.Put

local BLOCK_MOST = 300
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
local take = nil               -- { blocks, buf, n, prev, items, byq, date, at }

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
      return exact, whole, mask % 32 > 0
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
  return exact, whole or false, (q1 or q2 or q3 or q4 or q5) and true or false
end

function Outside.Figure(itemId, quality)
  local index = Index(quality)
  local exact, whole, byQuality
  if live then
    exact, whole, byQuality = FromLive(itemId, index)
  else
    exact, whole, byQuality = FromCopy(itemId, index)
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

function Outside.Begin(date, at)
  take = { blocks = {}, buf = {}, n = 0, prev = -1, items = 0, byq = 0, date = date, at = at }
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
  take = nil
  if t.n > 0 then
    t.blocks[#t.blocks + 1] = Digits.Text(t.buf, 1, t.n)
  end
  local held = world.outside
  local copy = { blocks = t.blocks, items = t.items, byq = t.byq, date = t.date, at = t.at }
  if t.items == 0 or held and held.items > t.items * 2 or not Sound(copy) then
    return false
  end
  world.outside = copy
  version = version + 1
  return true
end

GM.Outside = Outside
