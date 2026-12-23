-- Answers: the game's answers about items, kept by item id for the account, so that no id is asked twice in the
-- life of the saved data. Capture alone asks the game (capture/Answers) and puts here what it answered; facts and
-- the engine read here, and an id with no answer reads as none, never as a question.
--
--   Answers.PLAIN 1, Answers.GEAR 2, Answers.APART 3   the sort the game's answer gives an id (as Items' sorts)
--   Answers.CATEGORIES      the Market's categories by code (base/Categories.NAMES)
--   Answers.Put(itemId, sort, category, own, companion, piece, filed) -> true or false
--                           keeps one id's whole answer: its sort, its category's code, whether it goes for its own
--                           quality, whether it is a companion's, whether it is a piece of the set collection, and
--                           where a trader's Browse tab files it: the text of its category's key and its
--                           subcategory's (game/TradeSearch.Filed: "Weapons1/WeaponType1"), false where the game
--                           files it nowhere, nil where that was not asked. An id answered keeps its first answer
--                           (false), unless that answer is one to ask again (Answers.Again): the new answer then
--                           takes its place. A value out of its range is refused too, and written once a field in
--                           the log's `facts` area with its value
--   Answers.BUCKETS         256: the buckets the answers are kept in, by item id
--   Answers.Again(bucket, out) -> n
--                           fills out[1..n] with the ids of one bucket whose answer is to be asked of the game
--                           again: its category is retired (base/Categories.Again), or it was kept before the
--                           trader's filing was asked (filed 0)
--   Answers.Has(itemId)     the id has an answer
--   Answers.Of(itemId) -> sort, category, own, companion, piece, filed   nothing where the id has no answer. filed
--                           is the filing's code: 0 not asked, Answers.NOWHERE filed nowhere, else the code its text was given
--   Answers.Own(itemId)     true only where the answer says the item goes for its own quality
--   Answers.Category(itemId) -> code      0 where the id has no answer;  Answers.CategoryName(code)
--   Answers.NOWHERE         8,099: the filing code of an item the game's Browse tab files under no category
--   Answers.FilingCode(text) -> code      the code a filing's text is kept by, given the next one where it has none
--                           yet (so a reading can be asked for a filing no answer holds yet, and one that comes
--                           later is the same code); nil past the codes a record holds
--   Answers.Filing(code) -> text          the filing's text a code was given; nil past the last code given
--   Answers.PutRank(code, rank) -> true or false ; Answers.Rank(code) -> rank or nothing
--                           the rank of a level code (subtype * 51 + level): the level, or 1,000 + the champion
--                           points; 0 is no answer. Kept once
--   Answers.RanksPut() -> n   how many ranks were kept since the add-on loaded: a rank is every item's of that level code,
--                           and only the item asked about is touched for it (engine/Figures' Rests counts them)
--   Answers.Count()         how many ids are answered
-- Reading makes no garbage.
--
-- What is saved, under the root (for the account, whatever the megaserver): `answers` = { v, n, b, ranks, files }
--   v       2: the form of the records below
--   b       256 buckets by item id (id % 256 + 1), each a list of texts of at most 384 bytes, a text begun when the
--           last is full. A record is 8 bytes: item id 3 digits, sort 1, category 1, 1 of flags (own 1,
--           companion 2, piece 4), and the filing's code 2
--   files   the filings' texts, each at the place its code names: a code, once given, is never given again, so a
--           filing is the same code on every console whatever order a patch of the game lists its categories in
--   ranks   a list of texts of 5-byte records: level code 3 digits, rank 2
--   n       how many ids are answered
-- A store of the form before (no v: records of 6 bytes, no filing) is carried over as it opens, each record with
-- the filing 0, so every id is asked again for its filing alone (capture/Answers) and nothing is lost. A store of
-- another shape is begun anew as it opens (one log line): its ids are asked again as they are met.
local GM = GuildMarket
local Log = GM.Log
local Digits = GM.Digits
local Saved = GM.Saved

local Answers = {}

Answers.PLAIN, Answers.GEAR, Answers.APART = 1, 2, 3
Answers.CATEGORIES = GM.Categories.NAMES
Answers.BUCKETS = 256
Answers.NOWHERE = Digits.Most(2)

local floor, sub = math.floor, string.sub
local Again = GM.Categories.Again
local Get1, Get2, Get3, Put = Digits.Get1, Digits.Get2, Digits.Get3, Digits.Put

local BUCKETS = 256
local SIZE, OLD_SIZE, RANK_SIZE = 8, 6, 5
local FORM = 2
local TEXT_MOST = 384          -- bytes of one text: an answer added copies one short text, not a long one
local ID_MOST = Digits.Most(3)
local NOT_FILED = "##"          -- the digits of filing 0 (Digits: 0 is the byte 35)

local store = nil
local ranksPut = 0              -- ranks kept since the add-on loaded (Answers.RanksPut)
local byText = {}               -- a filing's code by its text, made as the store opens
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

local function Sound(held, size)
  if type(held) ~= "table" or type(held.n) ~= "number" or type(held.b) ~= "table" or not Texts(held.ranks, RANK_SIZE) then
    return false
  end
  for _, bucket in pairs(held.b) do
    if not Texts(bucket, size) then
      return false
    end
  end
  if size == SIZE then
    if type(held.files) ~= "table" then
      return false
    end
    for _, text in pairs(held.files) do
      if type(text) ~= "string" then
        return false
      end
    end
  end
  return true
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

-- The store of the form before carried over: each record of 6 bytes with the filing 0 after it, the texts split
-- again under the bound. Once, as it opens.
local function CarryOver(held)
  for index, bucket in pairs(held.b) do
    local texts = {}
    for k = 1, #bucket do
      local text = bucket[k]
      for at = 1, #text, OLD_SIZE do
        Append(texts, sub(text, at, at + OLD_SIZE - 1) .. NOT_FILED)
      end
    end
    held.b[index] = texts
  end
  held.v, held.files = FORM, {}
  Log.Add("saved D01", "the kept answers about items were carried over to records with the trader's filing: %.0f ids, "
    .. "each to be asked for its filing", held.n)
end

Saved.Part("answers", function()
  return true
end, function(_, root)
  local held = root.answers
  if held ~= nil and next(held) == nil then
    held = nil             -- the empty table a new tree is made with
  elseif held ~= nil and held.v == nil and Sound(held, OLD_SIZE) then
    CarryOver(held)
  elseif held ~= nil and not (held.v == FORM and Sound(held, SIZE)) then
    Log.Add("saved D01", "the kept answers about items had another shape and are begun anew: their items are asked again")
    held = nil
  end
  if held == nil then
    held = { v = FORM, n = 0, b = {}, ranks = {}, files = {} }
    root.answers = held
  end
  store = held
  for text in pairs(byText) do
    byText[text] = nil
  end
  for code, text in pairs(held.files) do
    byText[text] = code
  end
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

local function Whole(value, most)
  return type(value) == "number" and value >= 0 and value <= most and value == floor(value)
end

-- Refuses an answer: false, and the log told once for each field.
local function Refuse(field, value)
  Log.Once("answer " .. field, "facts A01", "an answer was refused: its %s %s has no place in the record", field, tostring(value))
  return false
end

-- Whether a kept record is one to ask the game again: its category retired, or its filing never asked.
local function AskAgain(text, at)
  return Again(Get1(text, at + 4), Get1(text, at + 5) % 2 == 1) or Get2(text, at + 6) == 0
end

-- A filing's code: its text's, given the next code where the text has none yet; NOWHERE for false, 0 for nil.
local function FilingOf(filed)
  if filed == false then
    return Answers.NOWHERE
  elseif filed == nil then
    return 0
  end
  local code = byText[filed]
  if not code then
    code = #store.files + 1
    if code >= Answers.NOWHERE then
      return nil
    end
    store.files[code], byText[filed] = filed, code
  end
  return code
end

function Answers.Put(itemId, sort, category, own, companion, piece, filed)
  if not Whole(itemId, ID_MOST) then
    return Refuse("item id", itemId)
  elseif not (Whole(sort, 3) and sort >= 1) then
    return Refuse("sort", sort)
  elseif not (Whole(category, #Answers.CATEGORIES) and category >= 1) then
    return Refuse("category", category)
  elseif not (filed == nil or filed == false or (type(filed) == "string" and #filed > 0 and #filed < 128)) then
    return Refuse("filing", filed)
  end
  local text, at, k = Find(itemId)
  if text and not AskAgain(text, at) then
    return false
  end
  local code = FilingOf(filed)
  if not code then
    return Refuse("filing", filed)
  end
  local flags = (own and 1 or 0) + (companion and 2 or 0) + (piece and 4 or 0)
  local n = Put(buf, 0, itemId, 3)
  n = Put(buf, n, sort, 1)
  n = Put(buf, n, category, 1)
  n = Put(buf, n, flags, 1)
  n = Put(buf, n, code, 2)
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

function Answers.Again(bucket, out)
  local n = 0
  for k = 1, store.b[bucket] and #store.b[bucket] or 0 do
    local text = store.b[bucket][k]
    for at = 1, #text, SIZE do
      if AskAgain(text, at) then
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
  return Get1(text, at + 3), Get1(text, at + 4), flags % 2 == 1, floor(flags / 2) % 2 == 1, flags >= 4,
    Get2(text, at + 6)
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

function Answers.FilingCode(text)
  return FilingOf(text)
end

function Answers.Filing(code)
  return store.files[code]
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
  ranksPut = ranksPut + 1
  return true
end

function Answers.RanksPut()
  return ranksPut
end

GM.Answers = Answers
