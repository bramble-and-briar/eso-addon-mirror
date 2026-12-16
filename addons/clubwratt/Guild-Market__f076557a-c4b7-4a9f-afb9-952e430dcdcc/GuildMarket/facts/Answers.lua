-- Answers: the game's answers about items, kept by item id for the account, so that no id is asked twice in the
-- life of the saved data. Capture alone asks the game (capture/Answers) and puts here what it answered; facts and
-- the engine read here, and an id with no answer reads as none, never as a question.
--
--   Answers.PLAIN 1, Answers.GEAR 2, Answers.APART 3   the sort the game's answer gives an id (as Items' sorts)
--   Answers.CATEGORIES      the Market's categories by code (base/Categories.NAMES)
--   Answers.Put(itemId, sort, category, own, companion, piece) -> true or false
--                           keeps one id's whole answer: its sort, its category's code, whether it goes for its own
--                           quality, whether it is a companion's, whether it is a piece of the set collection. An id
--                           answered keeps its first answer (false), unless that answer is one to ask again
--                           (base/Categories.Again: its category retired): the new answer then takes its place. A value out of its range
--                           is refused too, and written once a field in the log's `facts` area with its value
--   Answers.BUCKETS         256: the buckets the answers are kept in, by item id
--   Answers.Retired(bucket, out) -> n
--                           fills out[1..n] with the ids of one bucket whose answer is to be asked of the game
--                           again (base/Categories.Again)
--   Answers.Has(itemId)     the id has an answer
--   Answers.Of(itemId) -> sort, category, own, companion, piece      nothing where the id has no answer
--   Answers.Own(itemId)     true only where the answer says the item goes for its own quality
--   Answers.Category(itemId) -> code      0 where the id has no answer;  Answers.CategoryName(code)
--   Answers.PutRank(code, rank) -> true or false ; Answers.Rank(code) -> rank or nothing
--                           the rank of a level code (subtype * 51 + level): the level, or 1,000 + the champion
--                           points; 0 is no answer. Kept once
--   Answers.Count()         how many ids are answered
-- Reading makes no garbage.
--
-- What is saved, under the root (for the account, whatever the megaserver): `answers` = { n, b, ranks }
--   b       256 buckets by item id (id % 256 + 1), each a list of texts of at most 384 bytes, a text begun when the
--           last is full. A record is 6 bytes: item id 3 digits, sort 1, category 1, and 1 of flags (own 1,
--           companion 2, piece 4)
--   ranks   a list of texts of 5-byte records: level code 3 digits, rank 2
--   n       how many ids are answered
-- A store of another shape is begun anew as it opens (one log line): its ids are asked again as they are met.
local GM = GuildMarket
local Log = GM.Log
local Digits = GM.Digits
local Saved = GM.Saved

local Answers = {}

Answers.PLAIN, Answers.GEAR, Answers.APART = 1, 2, 3
Answers.CATEGORIES = GM.Categories.NAMES
Answers.BUCKETS = 256

local floor, sub = math.floor, string.sub
local Again = GM.Categories.Again
local Get1, Get2, Get3, Put = Digits.Get1, Digits.Get2, Digits.Get3, Digits.Put

local BUCKETS = 256
local SIZE, RANK_SIZE = 6, 5
local TEXT_MOST = 384          -- bytes of one text: an answer added copies one short text, not a long one
local ID_MOST = Digits.Most(3)

local store = nil
local buf = {}

-- Whether a list of texts is whole records of `size` bytes, each text under the saved limit.
local function Texts(list, size)
  if type(list) ~= "table" then
    return false
  end
  for _, text in pairs(list) do
    if type(text) ~= "string" or #text % size ~= 0 or #text > TEXT_MOST then
      return false
    end
  end
  return true
end

local function Sound(held)
  if type(held) ~= "table" or type(held.n) ~= "number" or type(held.b) ~= "table" or not Texts(held.ranks, RANK_SIZE) then
    return false
  end
  for _, bucket in pairs(held.b) do
    if not Texts(bucket, SIZE) then
      return false
    end
  end
  return true
end

Saved.Part("answers", function()
  return true
end, function(_, root)
  local held = root.answers
  if held ~= nil and next(held) == nil then
    held = nil             -- the empty table a new tree is made with
  elseif held ~= nil and not Sound(held) then
    Log.Add("saved D01", "the kept answers about items had another shape and are begun anew: their items are asked again")
    held = nil
  end
  if held == nil then
    held = { n = 0, b = {}, ranks = {} }
    root.answers = held
  end
  store = held
end)

-- The place of the id's record in its bucket: the text, where the record begins and the text's place in the
-- bucket; nothing where it has none.
local function Find(itemId)
  local bucket = store.b[itemId % BUCKETS + 1]
  if not bucket or itemId > ID_MOST then
    return nil
  end
  local a = floor(itemId / 8100)
  local b = floor(itemId / 90) % 90
  local c = itemId % 90
  for k = 1, #bucket do
    local text = bucket[k]
    for at = 1, #text, SIZE do
      if Get1(text, at + 2) == c and Get1(text, at + 1) == b and Get1(text, at) == a then
        return text, at, k
      end
    end
  end
  return nil
end

-- Adds a record to the end of a list of texts, beginning a text where the last is full.
local function Append(list, record)
  local last = #list
  if last > 0 and #list[last] + #record <= TEXT_MOST then
    list[last] = list[last] .. record
  else
    list[last + 1] = record
  end
end

local function Whole(value, most)
  return type(value) == "number" and value >= 0 and value <= most and value == floor(value)
end

-- Refuses an answer: false, and the log told once for each field.
local function Refuse(field, value)
  Log.Once("answer " .. field, "facts A01", "an answer was refused: its %s %s has no place in the record", field, tostring(value))
  return false
end

function Answers.Put(itemId, sort, category, own, companion, piece)
  if not Whole(itemId, ID_MOST) then
    return Refuse("item id", itemId)
  elseif not (Whole(sort, 3) and sort >= 1) then
    return Refuse("sort", sort)
  elseif not (Whole(category, #Answers.CATEGORIES) and category >= 1) then
    return Refuse("category", category)
  end
  local text, at, k = Find(itemId)
  if text and not Again(Get1(text, at + 4), Get1(text, at + 5) % 2 == 1) then
    return false
  end
  local flags = (own and 1 or 0) + (companion and 2 or 0) + (piece and 4 or 0)
  local n = Put(buf, 0, itemId, 3)
  n = Put(buf, n, sort, 1)
  n = Put(buf, n, category, 1)
  n = Put(buf, n, flags, 1)
  local index = itemId % BUCKETS + 1
  if text then
    store.b[index][k] = sub(text, 1, at - 1) .. Digits.Text(buf, 1, n) .. sub(text, at + SIZE)
    return true
  end
  local bucket = store.b[index]
  if not bucket then
    bucket = {}
    store.b[index] = bucket
  end
  Append(bucket, Digits.Text(buf, 1, n))
  store.n = store.n + 1
  return true
end

function Answers.Retired(bucket, out)
  local n = 0
  for k = 1, store.b[bucket] and #store.b[bucket] or 0 do
    local text = store.b[bucket][k]
    for at = 1, #text, SIZE do
      if Again(Get1(text, at + 4), Get1(text, at + 5) % 2 == 1) then
        n = n + 1
        out[n] = Get3(text, at)
      end
    end
  end
  return n
end

function Answers.Has(itemId)
  return Find(itemId) ~= nil
end

function Answers.Of(itemId)
  local text, at = Find(itemId)
  if not text then
    return nil
  end
  local flags = Get1(text, at + 5)
  return Get1(text, at + 3), Get1(text, at + 4), flags % 2 == 1, floor(flags / 2) % 2 == 1, flags >= 4
end

function Answers.Own(itemId)
  local text, at = Find(itemId)
  return text ~= nil and Get1(text, at + 5) % 2 == 1
end

function Answers.Category(itemId)
  local text, at = Find(itemId)
  return text and Get1(text, at + 4) or 0
end

function Answers.CategoryName(code)
  return Answers.CATEGORIES[code]
end

function Answers.Count()
  return store.n
end

local function FindRank(code)
  local ranks = store.ranks
  for k = 1, #ranks do
    local text = ranks[k]
    for at = 1, #text, RANK_SIZE do
      if Get3(text, at) == code then
        return text, at
      end
    end
  end
  return nil
end

function Answers.Rank(code)
  local text, at = FindRank(code)
  return text and Get2(text, at + 3) or nil
end

function Answers.PutRank(code, rank)
  if not (Whole(code, ID_MOST) and Whole(rank, Digits.Most(2)) and rank > 0) or FindRank(code) then
    return false
  end
  local n = Put(buf, 0, code, 3)
  n = Put(buf, n, rank, 2)
  Append(store.ranks, Digits.Text(buf, 1, n))
  return true
end

GM.Answers = Answers
