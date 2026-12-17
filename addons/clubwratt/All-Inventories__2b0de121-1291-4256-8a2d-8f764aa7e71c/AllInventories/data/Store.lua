-- Store: the operations the capture calls, over the saved data and the index derived from it. Each does work
-- proportional to what changed; anything that walks a whole place is a step of Arrival, run by the job runner.
-- No game call: whatever the game supplies arrives as arguments (a link, its item type and equip type, whether the
-- item is id-only, a count). Place handles are session numbers; keys are Kinds.Key's.
--
-- The session
--   Store.Attach(root, megaserver, characterId)    begins a session over the saved root as the game handed it;
--        every saved place waits for the arrival pass (Arrival.Step), but the played character's bag and worn
--        gear, which wait for Store.OpenLive: they are never indexed from saved data (design section 6)
--   Store.Ready() -> true once the arrival pass has ended;  Store.Generation() -> rises with every change
--   Store.Place(kind, owner) -> p | nil;  Store.Info(p) -> kind as seen, owner;  Store.NextPlace(p) -> next p | nil
--   Store.SavedKind(p) -> kind as saved, owner (Info gives the kind a reader sees)
--   Store.DropPlace(p)                             the place and its counts gone (a guild left, a character gone)
-- A live place (slots the game reads now and sends events for; its slot operations follow its OpenLive)
--   Store.OpenLive(kind, owner) -> p               a whole new reading begins, kept aside until EndReading
--   Store.WriteSlot(p, slot, link, itemType, equipType, idOnly, count)   a slot written: the item may change
--        (a record outside the widths, Record.Outside, is not counted: the slot is emptied and a fault told once;
--        AddFurnishing and AddListing skip it the same way, AddListing returning nil)
--   Store.SetCount(p, slot, count)                 the same item, another count: one number written, nothing made
--   Store.EmptySlot(p, slot)
--   Store.Slot(p, slot) -> itemId, count, idOnly | nil when empty
--   Store.SlotItem(p, slot) -> item | nil          the item counted at the slot (compared with Items.Find(link))
--   Store.EndReading(p)                            the reading swapped into the saved data in one assignment
--   Store.CloseLive(p)                             no longer live: frozen by Arrival.FreezeStep
-- A house visited: Store.OpenHouse(houseId) -> p; Store.AddFurnishing(p, furnitureKey, link, itemType, equipType,
--   idOnly); Store.RemoveFurnishing(p, furnitureKey); Store.FreezeHouse(p) (queues its frozen form, built from
--   the visit's map); Store.EndVisit(p); Store.Visit(p) -> the visit's map, furniture key -> item (read only)
-- A reading or visit left unfinished: Store.Abandon(p) takes its counts out and counts the place again from the
--   saved table that still stands (a reading is kept aside, a visit's map frozen only at its end): one place walked
-- The places frozen since last asked: Store.FrozenKeys(into) -> n, their keys in into[1..n] (for the log)
-- A guild's own listings: Store.Guild(guildId) -> p; Store.AddListing(p, link, itemType, equipType, idOnly, count,
--   price, expires, seen) -> index; Store.RemoveListing(p, index) (the later listings move down one);
--   Store.NumListings(p);
--   Store.Listing(p, index) -> count, price, expires, seen
--   Store.SoldMark(p) -> time, eventId     the last sale of the guild's history read for its listings (capture/Sold),
--   Store.SetSoldMark(p, time, eventId)    0, 0 where none; saved with the listings. The event id is saved as its
--        decimal digits: an id of the game's may pass 2^31, which no saved number here reaches (design review D1)
-- Currencies: Store.WriteCurrency(characterId, currencyType, value) (0 removes it); Store.Currency(...) -> amount
local AI = AllInventories
local Saved, Kinds, Record, Link, Items, Postings, Forms, Policy =
  AI.Saved, AI.Kinds, AI.Record, AI.Link, AI.Items, AI.Postings, AI.Forms, AI.Policy

local Store = {}

local Field, Has, ID, ID_ONLY = Record.Field, Record.Has, Record.ID, Record.ID_ONLY
local BOUND, STOLEN, LONG, BRACKETS = Record.BOUND, Record.STOLEN, Record.LONG, Record.BRACKETS
local BAG, WORN, BANK, HOUSE, LISTED = Kinds.BAG, Kinds.WORN, Kinds.BANK, Kinds.HOUSE, Kinds.LISTED

-- A place's state: waiting for the arrival pass, waiting for its live reading, counted in the index, or gone.
local PENDING, AWAITING, INDEXED, DROPPED = 1, 2, 3, 4
Store.PENDING, Store.INDEXED = PENDING, INDEXED

-- By place number: key, kind as saved, owner, kind as seen, state, the table written (aside while a reading is
-- under way), the container it is saved in, the items by slot (live form), the house visit's map, a version that
-- rises with every change of form (a freeze under way checks it), whether a house map differs from its table.
local key, kind, owner, seen, state, tbl, home, slotItem, map, version, dirty, queued, ended
local numberOf, places, server, unsaved, character, generation, ready, pending, pendingAt, freezeQueue
local frozenKeys, frozenCount = {}, 0
generation = 0

-- Every session table empty. Before the first Attach the store stands so, over a megaserver with no place and no
-- currency, and every reader answers as for an account that holds nothing (Ready() false).
local function Empty()
  key, kind, owner, seen, state, tbl, home = {}, {}, {}, {}, {}, {}, {}
  slotItem, map, version, dirty, numberOf, queued, ended = {}, {}, {}, {}, {}, {}, {}
  places, ready, pending, pendingAt, freezeQueue, frozenCount = 0, false, {}, 1, {}, 0
  server, unsaved, character = { places = {}, currencies = {} }, {}, nil
end
Empty()

function Store.Attach(root, megaserver, characterId)
  Items.Reset()
  Postings.Reset()
  Empty()
  server, character = Saved.Open(root, megaserver), characterId
  generation = generation + 1
  for k, t in pairs(server.places) do
    local p = Store.Register(k, t.kind, t.owner, t, server.places)
    if (t.kind == BAG or t.kind == WORN) and t.owner == characterId then
      state[p] = AWAITING
    else
      pending[#pending + 1] = p
    end
  end
end

-- For Arrival and the operations below: a place numbered for the session, pending until indexed.
function Store.Register(k, kindValue, ownerValue, t, container)
  assert(places + 1 < Postings.PLACES, "Store: more places in one session than a posting can name")
  places = places + 1
  local p = places
  key[p], kind[p], owner[p], seen[p] = k, kindValue, ownerValue, Kinds.Seen(kindValue, ownerValue, character)
  state[p], tbl[p], home[p], version[p], numberOf[k] = PENDING, t, container, 0, p
  return p
end

local function Changed()
  generation = generation + 1
end

function Store.Ready() return ready end
function Store.Generation() return generation end
function Store.Info(p) return seen[p], owner[p] end
function Store.SavedKind(p) return kind[p], owner[p] end
function Store.Table(p) return tbl[p] end

function Store.Place(kindValue, ownerValue)
  return numberOf[Kinds.Key(kindValue, ownerValue)]
end

function Store.NextPlace(p)
  p = (p or 0) + 1
  while p <= places and state[p] == DROPPED do
    p = p + 1
  end
  if p <= places then
    return p
  end
end

-- For Arrival: the next place the pass has to index, and the pass's end.
function Store.NextPending()
  while pendingAt <= #pending do
    local p = pending[pendingAt]
    pendingAt = pendingAt + 1
    if state[p] == PENDING then
      return p
    end
  end
end

function Store.PassEnded()
  ready = true
  Changed()
end

-- For Arrival: one record of place p counted in the index. A frozen place holds one record an item (stacks are
-- merged as it is built), so its posting is made with no search.
function Store.Index(p, slot, a, b, count, link)
  local item = Items.Of(a, b, link)
  local s = slotItem[p]
  if s then
    Postings.Add(item, p, count)
    s[slot] = item
  else
    Postings.Put(item, p, count)
  end
end

local function QueueFreeze(p)
  if not queued[p] then
    queued[p] = true
    freezeQueue[#freezeQueue + 1] = p
  end
end

function Store.Indexed(p, slots)
  state[p] = INDEXED
  if slots and kind[p] ~= LISTED then
    QueueFreeze(p)
  end
end

function Store.BeginSlots(p)
  slotItem[p] = {}
end

local cursor = {}

-- Place p's counts taken out of the index, from what was counted: the visit's map, the items by slot, or the
-- frozen records decoded again (work proportional to the place).
local function Unindex(p)
  local m, s, t = map[p], slotItem[p], tbl[p]
  if m then
    for _, item in pairs(m) do
      Postings.Add(item, p, -1)
    end
  elseif s then
    local c = t.c
    for slot = 1, t.n do
      local item = s[slot]
      if item then
        Postings.Add(item, p, -c[slot])
      end
    end
  elseif t then
    Forms.ReadBegin(cursor)
    local slot, a, b, count, link = Forms.ReadNext(t, cursor)
    while slot do
      Postings.Add(Items.Of(a, b, link), p, -count)
      slot, a, b, count, link = Forms.ReadNext(t, cursor)
    end
  end
  map[p], slotItem[p] = nil, nil
end

local function Restart(p)
  if state[p] == INDEXED then
    Unindex(p)
  end
  state[p], version[p], queued[p], ended[p] = INDEXED, version[p] + 1, nil, nil
end

local function Opened(kindValue, ownerValue, container)
  local k = Kinds.Key(kindValue, ownerValue)
  local p = numberOf[k] or Store.Register(k, kindValue, ownerValue, nil, container)
  Restart(p)
  home[p] = container
  return p
end

-- The record numbers of a link as the game gave it, and the link when it is to be kept (long); nil, with a fault
-- told once (AI.Fault), for a record a field of which is outside its width: that record is not counted.
local function Numbers(link, itemType, equipType, idOnly)
  local id, subtype, level, bound, stolen, style, compact = Link.Parse(link)
  local field, value, most = Record.Outside(id, subtype, level, itemType, equipType)
  if field then
    AI.Fault("record", ("%s %s is outside 0..%d: item %d not counted"):format(field, tostring(value), most, id))
    return nil
  end
  local flags = (idOnly and ID_ONLY or 0) + (bound == 1 and BOUND or 0) + (stolen == 1 and STOLEN or 0)
    + (style == 1 and BRACKETS or 0) + (compact and 0 or LONG)
  return Record.A(id, subtype), Record.B(level, itemType, equipType, flags), (not compact) and link or nil
end

local function Put(p, slot, a, b, count, keep)
  local t, s = tbl[p], slotItem[p]
  if s then
    local old = s[slot]
    if old then
      Postings.Add(old, p, -t.c[slot])
    end
    local item = Items.Of(a, b, keep)
    Postings.Add(item, p, count)
    s[slot] = item
  end
  t.a[slot], t.b[slot], t.c[slot], t.l[slot] = a, b, count, keep
  if slot > t.n then
    t.n = slot
  end
  Changed()
end

function Store.OpenLive(kindValue, ownerValue)
  local p = Opened(kindValue, ownerValue, (kindValue == BANK and not Policy.BANK_SAVED) and unsaved or server.places)
  tbl[p], slotItem[p] = Forms.NewLive(kindValue, ownerValue), {}
  Changed()
  return p
end

function Store.WriteSlot(p, slot, link, itemType, equipType, idOnly, count)
  local a, b, keep = Numbers(link, itemType, equipType, idOnly)
  if not a then
    return Store.EmptySlot(p, slot)
  end
  Put(p, slot, a, b, count, keep)
end

function Store.SetCount(p, slot, count)
  if count == 0 then
    return Store.EmptySlot(p, slot)
  end
  local t, s = tbl[p], slotItem[p]
  local old = t.c[slot]
  if s then
    Postings.Add(s[slot], p, count - old)
  end
  t.c[slot] = count
  Changed()
end

function Store.EmptySlot(p, slot)
  local t, s = tbl[p], slotItem[p]
  if not t.a[slot] then
    return
  end
  if s then
    Postings.Add(s[slot], p, -t.c[slot])
    s[slot] = nil
  end
  t.a[slot], t.b[slot], t.c[slot], t.l[slot] = nil, nil, nil, nil
  Changed()
end

function Store.Slot(p, slot)
  local t = tbl[p]
  local a = t.a[slot]
  if a then
    return Field(a, ID), t.c[slot], Has(t.b[slot], ID_ONLY)
  end
end

function Store.SlotItem(p, slot)
  local s = slotItem[p]
  return s and s[slot]
end

function Store.EndReading(p)
  local container = home[p]
  if container == unsaved then
    server.places[key[p]] = nil
  end
  container[key[p]] = tbl[p]
end

function Store.CloseLive(p)
  QueueFreeze(p)
end

function Store.OpenHouse(houseId)
  local p = Opened(HOUSE, houseId, server.places)
  map[p], dirty[p] = {}, true
  Changed()
  return p
end

function Store.AddFurnishing(p, furnitureKey, link, itemType, equipType, idOnly)
  local a, b, keep = Numbers(link, itemType, equipType, idOnly)
  if not a then
    return Store.RemoveFurnishing(p, furnitureKey)
  end
  local item = Items.Of(a, b, keep)
  local m = map[p]
  if m[furnitureKey] then
    Postings.Add(m[furnitureKey], p, -1)
  end
  m[furnitureKey] = item
  Postings.Add(item, p, 1)
  dirty[p] = true
  Changed()
end

function Store.RemoveFurnishing(p, furnitureKey)
  local m = map[p]
  local item = m[furnitureKey]
  if item then
    Postings.Add(item, p, -1)
    m[furnitureKey] = nil
    dirty[p] = true
    Changed()
  end
end

function Store.FreezeHouse(p)
  if dirty[p] then
    dirty[p] = false
    QueueFreeze(p)
  end
end

-- The visit's map stays until its frozen form stands in the saved data.
function Store.EndVisit(p)
  Store.FreezeHouse(p)
  if queued[p] then
    ended[p] = true
  else
    map[p], dirty[p] = nil, nil
  end
end

-- For Arrival: the next place to freeze with its version, the visit's map and its items by slot; a place opened
-- again since it was queued is passed over.
function Store.NextToFreeze()
  local p = table.remove(freezeQueue, 1)
  while p and not queued[p] do
    p = table.remove(freezeQueue, 1)
  end
  if p then
    return p, version[p], map[p], slotItem[p]
  end
end

function Store.Visit(p)
  return map[p]
end

-- The work of Arrival.Step for one place, done now: it is called as the player leaves (a load screen comes).
function Store.Abandon(p)
  if state[p] == INDEXED then
    Unindex(p)
  end
  local t = home[p][key[p]]
  tbl[p], version[p], queued[p], ended[p], dirty[p] = t, version[p] + 1, nil, nil, nil
  state[p] = INDEXED
  if t then
    local slots = not Forms.IsFrozen(t)
    if slots then
      Store.BeginSlots(p)
    end
    Forms.ReadBegin(cursor)
    local slot, a, b, count, link = Forms.ReadNext(t, cursor)
    while slot do
      Store.Index(p, slot, a, b, count, link)
      slot, a, b, count, link = Forms.ReadNext(t, cursor)
    end
    Store.Indexed(p, slots)
  end
  Changed()
end

function Store.FrozenKeys(into)
  local n = frozenCount
  for i = 1, n do
    into[i], frozenKeys[i] = frozenKeys[i], nil
  end
  frozenCount = 0
  return n
end

function Store.Version(p)
  return state[p] == INDEXED and version[p]
end

function Store.Frozen(p, t)
  tbl[p], slotItem[p], queued[p] = t, nil, nil
  home[p][key[p]] = t
  frozenCount = frozenCount + 1
  frozenKeys[frozenCount] = key[p]
  if ended[p] then
    map[p], dirty[p], ended[p] = nil, nil, nil
  end
  version[p] = version[p] + 1
end

function Store.DropPlace(p)
  if state[p] == INDEXED then
    Unindex(p)
  end
  home[p][key[p]] = nil
  numberOf[key[p]], state[p], tbl[p], version[p], queued[p] = nil, DROPPED, nil, version[p] + 1, nil
  map[p], slotItem[p] = nil, nil
  Changed()
end

function Store.Guild(guildId)
  local p = Store.Place(LISTED, guildId)
  if not p then
    p = Store.Register(Kinds.Key(LISTED, guildId), LISTED, guildId, Forms.NewListed(LISTED, guildId), server.places)
    server.places[key[p]], state[p], slotItem[p] = tbl[p], INDEXED, {}
  end
  return p
end

function Store.AddListing(p, link, itemType, equipType, idOnly, count, price, expires, seenAt)
  local t = tbl[p]
  local index = t.n + 1
  local a, b, keep = Numbers(link, itemType, equipType, idOnly)
  if not a then
    return nil
  end
  Put(p, index, a, b, count, keep)
  t.price[index], t.expires[index], t.seen[index] = price, expires, seenAt
  return index
end

local LISTING_ARRAYS = { "a", "b", "c", "l", "price", "expires", "seen" }

function Store.RemoveListing(p, index)
  local t, s = tbl[p], slotItem[p]
  if s then
    Postings.Add(s[index], p, -t.c[index])
  end
  local n = t.n
  for i = 1, #LISTING_ARRAYS do
    local column = t[LISTING_ARRAYS[i]]
    for k = index, n do
      column[k] = column[k + 1]
    end
  end
  if s then
    for k = index, n do
      s[k] = s[k + 1]
    end
  end
  t.n = n - 1
  Changed()
end

function Store.NumListings(p)
  return tbl[p].n
end

function Store.Listing(p, index)
  local t = tbl[p]
  return t.c[index], t.price[index], t.expires[index], t.seen[index]
end

function Store.SoldMark(p)
  local t = tbl[p]
  return t.soldTime or 0, tonumber(t.soldId) or 0
end

function Store.SetSoldMark(p, time, eventId)
  local t = tbl[p]
  t.soldTime, t.soldId = time, string.format("%.0f", eventId)
end

function Store.ListingItem(p, index)
  local s = slotItem[p]
  return s and s[index]
end

function Store.WriteCurrency(characterId, currencyType, value)
  local amounts = server.currencies[characterId]
  if not amounts then
    if value == 0 then return end
    amounts = {}
    server.currencies[characterId] = amounts
  end
  amounts[currencyType] = value ~= 0 and value or nil
  Changed()
end

function Store.Currency(characterId, currencyType)
  local amounts = server.currencies[characterId]
  return amounts and amounts[currencyType] or 0
end

function Store.DropCurrencies(characterId)
  server.currencies[characterId] = nil
  Changed()
end

-- For the instruments of design section 11 (what is held at rest): every table the session holds.
function Store.Held(into)
  Items.Held(into)
  Postings.Held(into)
  into.server, into.unsaved, into.key, into.kind, into.owner, into.seen, into.state = server, unsaved, key, kind,
    owner, seen, state
  into.tbl, into.home, into.slotItem, into.map, into.version, into.dirty, into.numberOf = tbl, home, slotItem, map,
    version, dirty, numberOf
  into.pending, into.freezeQueue, into.queued, into.ended = pending, freezeQueue, queued, ended
  return into
end

AI.Store = Store