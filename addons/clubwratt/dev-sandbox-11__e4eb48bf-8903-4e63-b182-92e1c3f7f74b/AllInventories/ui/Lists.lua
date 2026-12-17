-- Lists: the screen's lists, derived when asked, as jobs on the runner (design section 10: lists are walks of
-- numbers at the moment asked). Nothing here is kept in step with the data: a count is made again when the data's
-- generation or the source has moved.
--
-- The count: one walk of every item numbered this session gives each its category (once a UI load: an item's type
-- does not change) and the copies held under the source, and each category the number of items it holds.
-- A list: the items of a category held under the source, or a guild's listings, in the order shown: by section,
-- then name. What a row shows of an item (name, icon, quality, section) is asked of the game for the items of the
-- list being made only, once a UI load an item, and kept by item number.
-- Words (the tab's search): an item is in a list, and counted in a category, only where its name holds them,
-- without regard to case; words of fewer than two characters hold for every name, as the game's own search
-- filters from two (textsearchmanager.lua:43-46). The test is a pass over the rows already made, as their names are
-- known (each name is asked once a UI load, as for any list), and makes no string a row: one pattern is made of
-- the words, each letter matching either case. With words, the count first asks the names of every item held
-- under the source, as the list ALL ITEMS asks them.
--
--   Lists.Start(source, category, guildId, onDone, onFail, words) -> the job begun: the count where it is stale,
--        then the list of `category` (an index of Categories.LIST), or of the guild's listings, or neither (both
--        nil); onDone() once it stands, onFail() where a step threw (the fault is logged). A job under way is ended
--        first, and neither is called for it
--   Lists.Stop()                    the job under way ended, and the pattern of its words let go
--   Lists.Holds(item) -> true where the item's name holds the words of the list last made (every item for none)
--   Lists.Chars(text) -> characters  the text's length in characters (UTF-8)
--   Lists.Count(category) -> items held under the source there (whose names hold the words)
--   Lists.Size() -> rows of the list
--   Lists.Row(i) -> item, count, name, icon, quality, section
--   Lists.Price(i) -> price, expires    of a guild's listing; nil for an item's row
local AI = AllInventories
local Categories, ItemFacts, Jobs = AI.Categories, AI.ItemFacts, AI.Jobs

local Lists = {}

-- Items a step of the count walks: numbers only, a few array reads an item. The arrival pass takes 100 saved
-- records a step for the same reason (Session.PASS_RECORDS): about 0.1 ms here, a step well inside the frame's
-- share at the bench's factor of 13 for the console.
Lists.COUNT_ITEMS = 100
-- Items a step asks the game about: five to seven game calls an item, so about a hundred calls a step, as the
-- capture's step reads 40 slots at two or three calls each.
Lists.ASK_ITEMS = 16
-- Rows a step of the words' pass tests: one string.find a row, of the order of the count's step.
Lists.MATCH_ITEMS = 100
-- The fewest characters the game's own search filters by (textsearchmanager.lua:43-46).
Lists.WORDS_LEAST = 2

local JOB = "screen list"

local category, held, per = {}, {}, {}       -- by item: its category, copies under the source; by category: items
local countedAt, countedSource, countedWords = -1, 0, nil
local pattern = nil                          -- the words of the job under way as a pattern; nil for none

-- A letter matches either case; the pattern's own characters stand for themselves.
local CASE = {}
for b = 65, 90 do
  local upper, lower = string.char(b), string.char(b + 32)
  CASE[upper] = "[" .. lower .. upper .. "]"
  CASE[lower] = CASE[upper]
end

function Lists.Chars(text)
  local n = 0
  for i = 1, #text do
    local b = string.byte(text, i)
    if b < 128 or b >= 192 then
      n = n + 1
    end
  end
  return n
end

local function Pattern(words)
  if not words or Lists.Chars(words) < Lists.WORDS_LEAST then
    return nil
  end
  return (string.gsub(string.gsub(words, "[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"), "%a", CASE))
end
local name, icon, quality, section = {}, {}, {}, {}   -- by item, once asked
local list, size = {}, 0                     -- the rows: item numbers, or listing numbers of `listed`
local listed, listings, ofGuild = {}, 0, false   -- a guild's listings: 5 numbers each (AllInventories.Listings)

local function CountBegin(state)
  for c = 1, #Categories.LIST do
    per[c] = 0
  end
  state.at, state.kinds = 1, Categories.Kinds(state.source)
  return true
end

local function Held(item, kinds)
  if not kinds then
    return AI.Total(item)
  end
  local sum = 0
  for place, count in AI.Places(item) do
    if kinds[(AI.PlaceInfo(place))] then
      sum = sum + count
    end
  end
  return sum
end

local function CountStep(state)
  local n = AI.NumItems()
  local last = math.min(n, state.at + Lists.COUNT_ITEMS - 1)
  for item = state.at, last do
    local c = category[item]
    if not c then
      local _, itemType = AI.ItemClass(item)
      c = Categories.Of(itemType)
      category[item] = c
    end
    local sum = Held(item, state.kinds)
    held[item] = sum
    if sum > 0 then
      per[c] = per[c] + 1
      per[Categories.ALL] = per[Categories.ALL] + 1
    end
  end
  state.at = last + 1
  if last >= n then
    countedAt, countedSource, countedWords = state.generation, state.source, nil
    return true
  end
end

local function Collect(state)
  size, ofGuild = 0, false
  local want = state.category
  for item = 1, AI.NumItems() do
    if (held[item] or 0) > 0 and (want == Categories.ALL or category[item] == want) then
      size = size + 1
      list[size] = item
    end
  end
  state.asked = 0
  return true
end

local function CollectListings(state)
  listings = AI.Listings(state.guild, listed)
  size, ofGuild = listings, true
  for k = 1, listings do
    list[k] = k
  end
  state.asked = 0
  return true
end

local function ItemOf(row)
  local at = list[row]
  return ofGuild and listed[5 * at - 4] or at
end

function Lists.Holds(item)
  if not pattern then
    return true
  end
  local text = name[item]
  return text ~= nil and string.find(text, pattern) ~= nil
end

-- With words, the count's names: every item held under the source, as ALL ITEMS collects them.
local function CollectHeld(state)
  state.category = Categories.ALL
  return Collect(state)
end

-- The rows whose names hold the words, kept in place and in order; the rest let go.
local function MatchBegin(state)
  state.at, state.kept = 1, 0
  return true
end

local function Match(state)
  local last = math.min(size, state.at + Lists.MATCH_ITEMS - 1)
  for k = state.at, last do
    if Lists.Holds(ItemOf(k)) then
      state.kept = state.kept + 1
      list[state.kept] = list[k]
    end
  end
  state.at = last + 1
  if last >= size then
    size = state.kept
    return true
  end
end

-- The count again, of the items whose names hold the words.
local function CountMatchBegin(state)
  countedAt = -1 -- the count is unfiltered no more until this pass ends
  for c = 1, #Categories.LIST do
    per[c] = 0
  end
  state.at = 1
  return true
end

local function CountMatching(state)
  local last = math.min(size, state.at + Lists.MATCH_ITEMS - 1)
  for k = state.at, last do
    local item = list[k]
    if Lists.Holds(item) then
      per[category[item]] = per[category[item]] + 1
      per[Categories.ALL] = per[Categories.ALL] + 1
    end
  end
  state.at = last + 1
  if last >= size then
    size = 0
    countedAt, countedSource, countedWords = state.generation, state.source, state.words
    return true
  end
end

local function Ask(state)
  local asked, k = 0, state.asked
  while k < size and asked < Lists.ASK_ITEMS do
    k = k + 1
    local item = ItemOf(k)
    if not name[item] then
      local link = AI.ItemLink(item)
      local _, itemType, equipType = AI.ItemClass(item)
      name[item] = ItemFacts.Name(link)
      icon[item], quality[item] = ItemFacts.Look(link)
      section[item] = ItemFacts.Section(link, itemType, equipType)
      asked = asked + 1
    end
  end
  state.asked = k
  return k >= size
end

local function Before(a, b)
  local sa, sb = section[a], section[b]
  if sa ~= sb then
    return sa < sb
  end
  local na, nb = name[a], name[b]
  if na ~= nb then
    return na < nb
  end
  return a < b
end

local function ListingBefore(a, b)
  local ia, ib = listed[5 * a - 4], listed[5 * b - 4]
  if ia ~= ib then
    return Before(ia, ib)
  end
  return a < b
end

local function Sort()
  for k = #list, size + 1, -1 do
    list[k] = nil
  end
  table.sort(list, ofGuild and ListingBefore or Before)
  return true
end

function Lists.Stop()
  Jobs.Stop(JOB, "another view")
  pattern = nil
end

local function Add(steps, ...)
  for i = 1, select("#", ...) do
    steps[#steps + 1] = select(i, ...)
  end
end

function Lists.Start(source, wantCategory, guildId, onDone, onFail, words)
  Lists.Stop()
  pattern = Pattern(words)
  words = pattern and words or nil
  local generation = AI.Generation()
  local steps = {}
  if countedAt ~= generation or countedSource ~= source or countedWords ~= words then
    Add(steps, CountBegin, CountStep)
    if words then
      Add(steps, CollectHeld, Ask, CountMatchBegin, CountMatching)
    end
  end
  if wantCategory or guildId then
    Add(steps, function(state)
      state.category = wantCategory
      return true
    end, guildId and CollectListings or Collect, Ask)
    if words then
      Add(steps, MatchBegin, Match)
    end
    Add(steps, Sort)
  end
  local function Begin(state)
    state.source, state.generation, state.category, state.guild = source, generation, wantCategory, guildId
    state.words = words
    return true
  end
  table.insert(steps, 1, Begin)
  Jobs.Start(JOB, steps, function(_, outcome)
    if outcome == "done" then
      onDone()
    elseif not string.find(outcome, "^stopped") then
      AI.Fault("screen list", outcome)
      onFail()
    end
  end, Jobs.SCREEN_MS)
end

function Lists.Count(c)
  return per[c] or 0
end

function Lists.Size()
  return size
end

function Lists.Row(i)
  local at = list[i]
  local item = ofGuild and listed[5 * at - 4] or at
  local count = ofGuild and listed[5 * at - 3] or held[item]
  return item, count, name[item], icon[item], quality[item], section[item]
end

function Lists.Price(i)
  if ofGuild then
    local at = list[i]
    return listed[5 * at - 2], listed[5 * at - 1]
  end
end

AI.Lists = Lists
