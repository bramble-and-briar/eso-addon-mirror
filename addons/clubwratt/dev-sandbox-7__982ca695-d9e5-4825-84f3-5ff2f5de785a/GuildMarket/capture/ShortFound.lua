-- ShortFound: what the trader open was shown to have of each thing on the Short List (game/ShoppingList), by the live
-- searches made for it at this visit (features/shortlist/Round.lua sends them and hands each page in here). What is on
-- record of the trader decides nothing here (James, 2026-12-31: "I just want to search for those things specifically,
-- rather than relying on our buy list and cached data"). The view of it is features/market/ShortView.lua.
--
-- A thing is an entry of the Short List, in its order: an item (its link) or a saved search (its table). What was found
-- of it is the listings its pages showed, each as the page gave it: of an item those of its id and display quality, as
-- the library tells two items apart (ShoppingList.Same; those of another quality are counted, `others`, and not
-- listed); of a saved search every one (and where it keeps categories no trader can run, those its keeper takes: Takes).
-- His own are left out: he cannot buy them. A listing bought, or refused as already gone, leaves. All of it is let go as
-- the trader is left: nothing of it is saved.
--
--   ShortFound.CHANGED       "short list found": a thing's state or listings moved, or the Short List itself
--   ShortFound.Things() -> things, n   the things now, one table kept: each { key, link or search, state, pages (read of
--                            it), read (the listings on them), here (its listings, those bought out of it), others, more (the trader has more of it
--                            than the pages read), why }. state: DUE (to be searched), NOW (being searched), DONE (its
--                            pages were read), MISSED (they could not be: `why`, in a few words). Read only
--   ShortFound.Due() -> n    how many are to be searched at the trader open (all, where none was yet); 0 with no trader
--   ShortFound.Next(key) -> thing   the first to be searched; with a key, that one
--   ShortFound.Live()        whether anything was searched for at the trader open at this visit
--   ShortFound.Again(key)    every thing is to be searched again, what was found let go; with a key, that one
--   ShortFound.Begin(thing)  its search is under way
--   ShortFound.Take(thing) -> more   takes the page in the trader's results into it: whether the game says more follow
--   ShortFound.End(thing, why)   its searching is over: DONE, or with `why` MISSED
--   ShortFound.Drop(thing)   its searching was cut off (his Back): what was read stands; one of which no page showed any,
--                            with pages unread, is due
--   ShortFound.Left(seek)    a listing a purchase looked for (its seek: item, kind, stack, price, ends, seller) was seen gone
--   ShortFound.Each(thing, fn)   fn(row) for each of its listings, the cheapest for one first
--   ShortFound.Listing(row) -> item, kind, stack, total, ends, seller, id, thing, at   one listing (facts/Items' item and
--                            kind), whose it is and when its page was read; nothing once it has left
--   ShortFound.Name(thing)   its name as he reads it: the item's, or the saved search in a few words
--   ShortFound.Takes(fn)     handed in once as the add-on loads: fn(search, link) -> whether a saved search that keeps
--                            categories of its own takes an item (the Market's tree, a layer above)
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Loop = GM.Loop
local TradingHouse = GM.TradingHouse
local ShoppingList = GM.ShoppingList
local TradeSearch = GM.TradeSearch
local ItemInfo = GM.ItemInfo
local Items = GM.Items
local TraderPage = GM.TraderPage

local ShortFound = {}

ShortFound.CHANGED = "short list found"
ShortFound.DUE, ShortFound.NOW, ShortFound.DONE, ShortFound.MISSED = "due", "now", "done", "missed"
local DUE, NOW, DONE, MISSED = ShortFound.DUE, ShortFound.NOW, ShortFound.DONE, ShortFound.MISSED

Signal.Declare(ShortFound.CHANGED)

local things, count = {}, 0
local byKey = {}                -- the things by key, those off the Short List let go at the next look
local entries = {}              -- scratch: the library's entries
local stale = true              -- the Short List changed since `things` was made
local takes = nil
-- The listings found, by row: whose (the thing), item, kind, stack, total, ends, seller, and the game's id of each.
local L = { of = {}, link = {}, item = {}, kind = {}, stack = {}, total = {}, ends = {}, seller = {}, id = {},
  at = {} }
local last = 0
local order = {}                -- scratch of Each

local function Reset(thing)
  thing.state, thing.pages, thing.read, thing.here, thing.others, thing.more, thing.why = DUE, 0, 0, 0, 0, false, nil
  thing.seen = {}               -- by the game's id of a listing: true once a page showed it (a page moves as listings go)
end

local function Look()
  if not stale then
    return
  end
  stale = false
  local n = ShoppingList.Short(entries)
  for i = 1, math.max(n, count) do
    local entry = i <= n and entries[i] or nil
    local key = entry and (entry.itemLink or "search " .. tostring(entry.searchId))
    local thing = key and byKey[key]
    if key and not thing then
      thing = { key = key, link = entry.itemLink, search = entry.search, searchId = entry.searchId, label = entry.label }
      Reset(thing)
    end
    things[i] = thing
  end
  count = n
  for key in pairs(byKey) do
    byKey[key] = nil
  end
  for i = 1, count do
    byKey[things[i].key] = things[i]
  end
end

local function Leaves(row)
  local thing = L.of[row]
  if thing then
    thing.here = thing.here - 1
    L.of[row] = nil
  end
end

local function Empty(thing)
  for row = 1, last do
    if L.of[row] == thing then
      L.of[row] = nil
    end
  end
  Reset(thing)
end

local function Tell()
  Signal.Emit(ShortFound.CHANGED)
end

function ShortFound.Things()
  Look()
  return things, count
end

function ShortFound.Due()
  Look()
  local n = 0
  for i = 1, TradingHouse.Open() and count or 0 do
    n = n + (things[i].state == DUE and 1 or 0)
  end
  return n
end

function ShortFound.Next(key)
  Look()
  for i = 1, count do
    if things[i].state == DUE and (key == nil or things[i].key == key) then
      return things[i]
    end
  end
  return nil
end

function ShortFound.Live()
  Look()
  for i = 1, count do
    if things[i].state ~= DUE then
      return true
    end
  end
  return false
end

function ShortFound.Again(key)
  Look()
  for i = 1, count do
    if key == nil or things[i].key == key then
      Empty(things[i])
    end
  end
  Tell()
end

function ShortFound.Begin(thing)
  thing.state = NOW
  Tell()
end

-- Whether a listing is the thing's: false for an item's of another quality or trait, nil for one of another thing.
local function Fits(thing, link, quality)
  if thing.search then
    return takes == nil or takes(thing.search, link)
  elseif ShoppingList.Same(link, quality, thing.link) then
    return true
  end
  local item = Items.Find(thing.link)
  if item and item == Items.Find(link) then
    return false
  end
  return nil
end

function ShortFound.Take(thing)
  local now, me = Clock.Seconds(), TraderPage.Me()
  for slot = 1, TradingHouse.Slots() do
    local link, stack, total, quality, _, seller, secondsLeft, id = TradingHouse.Listing(slot)
    local fits = nil
    if link and seller ~= me and not thing.seen[id] then
      thing.seen[id], fits = true, Fits(thing, link, quality)
    end
    local item, kind = nil, nil
    if fits then
      item, kind = Items.Find(link)
    end
    if item then
      last = last + 1
      L.of[last], L.item[last], L.kind[last], L.stack[last], L.total[last] = thing, item, kind, stack, total
      L.link[last], L.at[last] = link, now
      L.ends[last], L.seller[last], L.id[last] = now + secondsLeft, seller, id
      thing.here = thing.here + 1
    elseif fits == false and not thing.search then
      thing.others = thing.others + 1
    end
  end
  thing.read, thing.pages = thing.read + TradingHouse.Slots(), thing.pages + 1
  thing.more = select(5, TradingHouse.Search()) == true
  Tell()
  return thing.more
end

function ShortFound.End(thing, why)
  thing.state, thing.why = why and MISSED or DONE, why
  Tell()
end

function ShortFound.Drop(thing)
  if thing.here == 0 and (thing.pages == 0 or thing.more) then
    Reset(thing)
  else
    thing.state = DONE
  end
  Tell()
end

local function Cheaper(a, b)
  local one, other = L.total[a] / L.stack[a], L.total[b] / L.stack[b]
  if one ~= other then
    return one < other
  end
  return a < b
end

function ShortFound.Each(thing, fn)
  local n = 0
  for row = 1, last do
    if L.of[row] == thing then
      n = n + 1
      order[n] = row
    end
  end
  for i = #order, n + 1, -1 do
    order[i] = nil
  end
  table.sort(order, Cheaper)
  for i = 1, n do
    fn(order[i])
  end
end

function ShortFound.Listing(row)
  if not L.of[row] then
    return nil
  end
  return L.item[row], L.kind[row], L.stack[row], L.total[row], L.ends[row], L.seller[row], L.id[row], L.of[row], L.at[row]
end

function ShortFound.Name(thing)
  if thing.search then
    local words, rest
    if TradeSearch.Present() then
      words, rest = TradeSearch.Describe(thing.search)
    end
    return words or (rest ~= "" and rest) or tostring(thing.label)
  end
  local item = Items.Find(thing.link)
  return item and Items.Name(item) or ItemInfo.Title(GetItemLinkName(thing.link))
end

function ShortFound.Takes(fn)
  takes = fn
end

Signal.On(ShoppingList.SHORT_CHANGED, function()
  stale = true
  Tell()
end)

-- A listing bought here, or refused as already gone, stands no more.
local function Gone(guildId, id)
  local found = false
  if id ~= nil and guildId == TradingHouse.Open() then
    for row = 1, last do
      if L.of[row] and L.id[row] == id then
        Leaves(row)
        found = true
      end
    end
  end
  if found then
    Tell()
  end
end

Signal.On("purchase answered", function(bought, guildId, _, _, _, _, _, id)
  if bought then
    Gone(guildId, id)
  end
end)
-- (Declared by a file that loads after this one.)
Signal.On(Loop.LOADED, function()
  Signal.On("purchase refused", function(guildId, id, why)
    if why == "already gone" then
      Gone(guildId, id)
    end
  end)
end)

local HOUR = 3600               -- a listing's end is known to the hour (facts/Saved)

function ShortFound.Left(seek)
  for row = 1, last do
    if L.of[row] and L.item[row] == seek.item and L.kind[row] == seek.kind and L.stack[row] == seek.stack
        and L.total[row] == seek.price and (seek.seller == nil or L.seller[row] == seek.seller)
        and (seek.ends == nil or math.abs(L.ends[row] - seek.ends) <= HOUR) then
      Leaves(row)
      return Tell()
    end
  end
end

Signal.On("item folded", function(from, into)
  for row = 1, last do
    if L.of[row] and (L.item[row] == from or L.item[row] == into) then
      L.item[row], L.kind[row] = Items.Find(L.link[row])
    end
  end
end)

Signal.On("trader left", function()
  for i = 1, count do
    Reset(things[i])
  end
  for _, column in pairs(L) do
    for row = 1, last do
      column[row] = nil
    end
  end
  last = 0
  Tell()
end)

GM.ShortFound = ShortFound
