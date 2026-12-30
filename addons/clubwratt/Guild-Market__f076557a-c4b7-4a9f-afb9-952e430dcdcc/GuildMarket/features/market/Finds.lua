-- MarketFinds: the items the saved searches of the active Shopping List find, for the Shopping List's purple asterisk
-- (James, 2026-12-20: "I want the custom searches to correctly show a purple asterisk when it matches items on the
-- market pages"). An item is found by a saved search where the Market, that search set on it (MarketSearch.Apply:
-- its words, its categories, its quality, level, price and the category's own filters), would show the item: the
-- same spec the Market's reading is handed (MarketSpec.Fill, a holder of its own a search), held to one item at a
-- time (Readings.Matcher, Readings.Matches), or read whole for the rows under the search's line
-- (market/Searches.lua). Handed to game/ShoppingList as the finder of its Marked, which every page
-- that draws the asterisk asks, so a found item is marked as an item on the list is, on every such page.
--
-- What it holds: a test a saved search, made at the first ask after the library told a change (ShoppingList.Version
-- moved: a search put on, changed or taken off, another list made active), and a verdict an item asked about, kept until
-- that item is touched (a scan's page, a sale, an answer of its category: its figures may have moved), an item
-- folded into another, a change of the list, or KEEP_S from the last clearing (a listing that ran out meanwhile). So a page drawn again holds an item
-- to the searches once, and an item the words or the category leave out is never made (Readings.Matches). An item
-- held to a search's category whose trader's filing was never asked (a material: its link settled it, nothing was
-- asked) is judged meanwhile by the Market's own category, as the Market's reading judges it, and asked about as the
-- Market asks (Questions.Category, wanted as "marks" while a search is held to a category): its answer touches it.
-- An item too heavy to make as its row is drawn (Readings.Long) is held to them once a job has made it (engine/Later): it
-- is drawn as it was last found until then, and the place on show is asked again only where that turned out otherwise.
--
--   Finds.Spec(id) -> spec         the spec of the active list's saved search of that id, whose order and limit are its
--                                  reader's to set; nil where the list has none, or the game's model of the Browse tab is
--                                  not there
--   Finds.Takes(id, item, now) -> taken   whether that search finds the item now; nil: not known, a heavy item
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Readings = GM.Readings
local Questions = GM.Questions
local TradeSearch = GM.TradeSearch
local ShoppingList = GM.ShoppingList
local Search = GM.MarketSearch
local Spec = GM.MarketSpec
local Later = GM.Later
local Views = GM.Views
local Shell = GM.Shell

local Finds = {}

local KEEP_S = 300
local MARKS = "marks"           -- who wants categories, to Questions.Wanting

local tests, count = {}, 0      -- one a saved search: { id, holder, spec, M }; how many stand
local built = nil               -- the list's version the tests stand for (ShoppingList.Version)
local verdict = {}              -- by item: whether a saved search finds it
local last = {}                 -- by heavy item: whether one did as it was last made
local moved = false             -- a heavy item was made and found otherwise than it is drawn
local clearAt = 0               -- when the verdicts are let go next
local scratch = {}              -- the library's searches, as Build reads them

local function Clear()
  for item in pairs(verdict) do
    verdict[item] = nil
  end
end

local function Build()
  built, count = ShoppingList.Version(), 0
  local filing = false
  if not (ShoppingList.Searching() and TradeSearch.Present()) then
    Questions.Wanting(false, MARKS)
    return
  end
  local n = ShoppingList.Searches(scratch)
  for i = 1, n do
    local test = tests[i] or { holder = Search.Holder(), spec = {} }
    tests[i] = test
    test.id = scratch[i].searchId
    Spec.Fill(test.spec, Search.Apply(scratch[i].search), test.holder)
    test.M = Readings.Matcher(test.spec, test.M)
    filing = filing or test.spec.filed ~= nil
  end
  count = n
  Questions.Wanting(filing, MARKS)
end

-- The tests are of the list as it stands.
local function Current()
  if built ~= ShoppingList.Version() then
    Clear()
    Build()
  end
end

local function Test(id)
  Current()
  for i = 1, count do
    if tests[i].id == id then
      return tests[i]
    end
  end
  return nil
end

function Finds.Spec(id)
  local test = Test(id)
  return test and test.spec
end

function Finds.Takes(id, item, now)
  local test = Test(id)
  if not test then
    return false
  end
  return (Readings.Matches(test.M, item, now))
end

-- Whether a saved search finds the item (nil: not known until it is made; F: it is, its record), and whether its filing is
-- worth asking about.
local function Judge(item, now, F)
  local found, ask = false, false
  for i = 1, count do
    local taken, unfiled = Readings.Matches(tests[i].M, item, now, F)
    ask = ask or unfiled
    if taken then
      return true, false
    elseif taken == nil then
      found = nil
    end
  end
  return found, ask
end

local heavy
heavy = Later.New("a heavy item held to the saved searches", function(item, F)
  local found = Judge(item, F.now, F) == true
  verdict[item] = found
  if (last[item] == true) ~= found then
    last[item], moved = found, true
  end
  if moved and not Later.Wants(heavy) then
    moved = false
    local place = Shell.Place()
    local view = place and Views.Get(place.view)
    if view and view.get then
      Shell.Again()
    end
  end
end)

local function Found(item)
  if type(item) ~= "number" or item < 1 then
    return false
  end
  local now = Clock.Seconds()
  if now >= clearAt then
    Clear()
    clearAt = now + KEEP_S
  end
  Current()
  local found = verdict[item]
  if found == nil then
    local ask
    found, ask = Judge(item, now, nil)
    if ask then
      Questions.Category(item)      -- (its answer touches the item: its verdict is made again, and its row drawn)
    end
    verdict[item] = found
    if found == nil then
      Later.Ask(heavy, item)
      return last[item] == true
    end
  end
  return found
end

ShoppingList.Finds(Found)

Signal.On("item touched", function(item)
  if item then
    verdict[item] = nil
  end
end)

Signal.On("item folded", Clear)

GM.MarketFinds = Finds
