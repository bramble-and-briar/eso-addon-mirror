-- Lists: the screen's lists, derived when asked, as jobs on the runner (design section 10: lists are walks of
-- numbers at the moment asked). Nothing here is kept in step with the data: a count is made again when the data's
-- generation or the source has moved.
--
-- The count: one walk of every item numbered this session gives each its category (once a UI load: an item's type
-- does not change) and the copies held under the source, and each category the number of items it holds.
-- A list: the items of a category held under the source, or a guild's listings, in the order shown: by section,
-- then name. What a row shows of an item (name, icon, quality, section) is asked of the game for the items of the
-- list being made only, once a UI load an item, and kept by item number.
--
--   Lists.Start(source, category, guildId, onDone, onFail) -> the job begun: the count where it is stale, then
--        the list of `category` (an index of Categories.LIST), or of the guild's listings, or neither (both nil);
--        onDone() once it stands, onFail() where a step threw (the fault is logged). A job under way is ended
--        first, and neither is called for it
--   Lists.Stop()
--   Lists.Count(category) -> items held under the source there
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

local JOB = "screen list"

local category, held, per = {}, {}, {}       -- by item: its category, copies under the source; by category: items
local countedAt, countedSource = -1, 0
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
    countedAt, countedSource = state.generation, state.source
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
end

function Lists.Start(source, wantCategory, guildId, onDone, onFail)
  Lists.Stop()
  local generation = AI.Generation()
  local steps = {}
  if countedAt ~= generation or countedSource ~= source then
    steps[#steps + 1], steps[#steps + 2] = CountBegin, CountStep
  end
  if wantCategory or guildId then
    steps[#steps + 1] = guildId and CollectListings or Collect
    steps[#steps + 1], steps[#steps + 2] = Ask, Sort
  end
  local function Begin(state)
    state.source, state.generation, state.category, state.guild = source, generation, wantCategory, guildId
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
