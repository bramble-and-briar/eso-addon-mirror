-- Journal: the player's own trades and listings: his purchases, his own sales and the listings he put up, each
-- once, kept 180 days. No figure of the market is made from it; the Trades page reads it.
--
--   Journal.BOUGHT 1, Journal.SOLD 2, Journal.LISTED 3   the three sorts of record: a purchase, a sale of his, a
--                                   listing of his (its time when it was put up; units and price its stack's)
--   Journal.Add(sort, guildId, item, kind, units, price, time, eventId, fair, live) -> true or false
--                                   writes one record: the guild it was made in (its trader's), the item and kind,
--                                   the units, the price of the whole, when (seconds since 1970, kept to the
--                                   minute), the guild history's event id (0: none known yet; for a listing, the
--                                   minute since 2026 it was seen taken down, Saved.Minutes; 0: not seen), the Fair Price for
--                                   one at the time (0: none known; kept in tenths of gold) and whether it was
--                                   booked live (a purchase at the trader, a listing as it was posted). Refused
--                                   (false): a sort not one of the three, a guild id outside 0 to 5,904,899,999 or
--                                   an 8,100th guild, an item outside 1 to 728,999, a kind outside 1 to 8,099,
--                                   units outside 1 to 8,099, a price outside 1 to 5,904,899,999, a time outside
--                                   2026 to 2150, an event id past 2^53, a Fair Price past 53,144,099,999.9. A
--                                   refusal is written once a field in the log's `facts` area with its value.
--                                   Writes nothing else: whether the record is new is the caller's to know
--   Journal.Open(day) -> n          the records of a day (whole days since Saved.EPOCH: Saved.Days), newest first;
--                                   the cursor is the module's, good for this step
--   Journal.Read(i) -> sort, guildId, item, kind, units, price, time, eventId, fair, live
--   Journal.Set(i, eventId, fair, live) -> true or false
--                                   writes the cursor's i-th record again with those three values (the rest kept);
--                                   the cursor is spent: Open again to read on. Refused as Add refuses
--   Journal.Remove(i)               takes the cursor's i-th record out; the cursor is spent
--   Journal.Move(from, into, raise, most) -> moved, left
--                                   a fold's stage (facts/Items): up to `most` records of `from` are kept anew
--                                   under `into`, each kind raised by `raise`, as Sales.Move moves sales. An item
--                                   the journal never held costs no walk
--   Journal.Newest() -> day         the newest day a record was written for (nil before the first)
--   Journal.LastBought(item, kind) -> units, price
--                                   his newest purchase of that item and kind: its units and the price of the
--                                   whole; nothing where the journal holds none. Uses the cursor
--   Journal.Retain(now)             sets what merges shed: a record over 180 days old at `now`; nil: nothing
--   Journal.Store()                 the Runs store, for the tests' merges (upkeep takes it from Saved.Stores)
--   Journal.DAYS                    180
--
-- Add, Set, Remove and Move write through Runs; the caller ends its step with Saved.Flush.
--
-- What is saved in the world:
--   journal        a `Runs` store by day of 34-byte records: the sort plus 3 where booked live 1 digit, the minute
--                  (since 2026) 4, the guild's number in journalGuilds 2, the item 3, the kind 2, the units 2, the
--                  price 5, the event id 9 (its quotient by 90^5 in 4, the rest in 5), the Fair Price in tenths 6
--   journalGuilds  the guild ids the journal names, each once, 5 digits each, in texts of at most 355 ids: a guild's
--                  number is its place in them, from 1. A guild keeps its number for the life of the saved data
--   journalNewest  the newest day written
--
-- Held while the add-on runs: `holds`, by item, true for each item a record was written under since the add-on
-- loaded or found on the first Move's walk (at most his distinct items: 123 on his console, log line 49067).
local GM = GuildMarket
local Log = GM.Log
local Digits = GM.Digits
local Runs = GM.Runs
local Saved = GM.Saved

local Journal = {}

local Get1, Get2, Get3, Get4, Get5, Put = Digits.Get1, Digits.Get2, Digits.Get3, Digits.Get4, Digits.Get5, Digits.Put
local floor = math.floor

Journal.BOUGHT, Journal.SOLD, Journal.LISTED, Journal.DAYS = 1, 2, 3, 180

local WIDTH = 34
local LIVE = 3
local ID_WIDTH = 5           -- a guild id: 5,904,899,999 holds every 32-bit id
local IDS_TEXT = 355         -- guild ids in one text of journalGuilds: 1,775 bytes
local GUILDS_MOST = Digits.Most(2)
local HIGH = 90 ^ 5
local ID_MOST = 2 ^ 53
local EPOCH = Saved.EPOCH

local R = nil
local world = nil
local cut = 0
local order, count = {}, 0      -- the cursor: Runs places of the day's trades, newest first
local openDay = nil
local idOf, numberOf = {}, {}   -- a guild's id by its number, and its number by its id
local buf = {}
local holds = nil               -- by item: a record of it may be kept (nil until the first Move walks the store)

local function Keep(text, at)
  return Get4(text, at + 1) >= cut
end

local function GuildsSound(guilds)
  if guilds == nil then
    return true
  elseif type(guilds) ~= "table" then
    return false
  end
  for _, text in pairs(guilds) do
    if type(text) ~= "string" or #text % ID_WIDTH ~= 0 or #text > IDS_TEXT * ID_WIDTH then
      return false
    end
  end
  return true
end

-- The guilds' numbers as the saved texts give them.
local function ReadGuilds(guilds)
  idOf, numberOf = {}, {}
  local n = 0
  for t = 1, #guilds do
    local text = guilds[t]
    for at = 1, #text, ID_WIDTH do
      n = n + 1
      local id = Get5(text, at)
      idOf[n], numberOf[id] = id, n
    end
  end
end

Saved.Part("journal", function(w)
  return (w.journal == nil or Runs.Valid(w.journal)) and GuildsSound(w.journalGuilds)
    and (w.journalNewest == nil or type(w.journalNewest) == "number")
end, function(w)
  world = w
  holds = nil
  R = Runs.Attach(w, "journal", WIDTH)
  w.journalGuilds = w.journalGuilds or {}
  ReadGuilds(w.journalGuilds)
  Journal.Retain(nil)
  Saved.Store("journal", R)
end, function()
  Runs.Flush(R)
end)

function Journal.Store()
  return R
end

function Journal.Newest()
  return world and world.journalNewest
end

function Journal.Retain(now)
  if now then
    cut = Saved.Minutes(now - Journal.DAYS * 86400)
    R.keep = Keep
  else
    R.keep = nil
  end
end

-- The first field whose value has no place in a record, and that value; nothing where every one fits.
local function Unfit(sort, guildId, item, kind, units, price, minutes, eventId, tenths)
  if sort ~= Journal.BOUGHT and sort ~= Journal.SOLD and sort ~= Journal.LISTED then
    return "sort", sort
  elseif not Digits.Fits(guildId, ID_WIDTH) or not numberOf[guildId] and #idOf >= GUILDS_MOST then
    return "guild id", guildId
  elseif not (Digits.Fits(item, 3) and item >= 1) then
    return "item", item
  elseif not (Digits.Fits(kind, 2) and kind >= 1) then
    return "kind", kind
  elseif not (Digits.Fits(units, 2) and units >= 1) then
    return "units", units
  elseif not (Digits.Fits(price, 5) and price >= 1) then
    return "price", price
  elseif not Digits.Fits(minutes, 4) then
    return "minute", minutes
  elseif not (type(eventId) == "number" and eventId >= 0 and eventId <= ID_MOST and eventId == floor(eventId)) then
    return "event id", eventId
  elseif not Digits.Fits(tenths, 6) then
    return "Fair Price in tenths", tenths
  end
  return nil
end

-- Whether every value fits; where one does not, the log is told, once for each field.
local function Fits(sort, guildId, item, kind, units, price, minutes, eventId, tenths)
  local field, value = Unfit(sort, guildId, item, kind, units, price, minutes, eventId, tenths)
  if not field then
    return true
  end
  Log.Once("trade " .. field, "facts A01", "the journal refused a trade: its %s %s has no place in the record", field,
    tostring(value))
  return false
end

-- The guild's number, given where it has none.
local function Number(guildId)
  local number = numberOf[guildId]
  if number then
    return number
  end
  number = #idOf + 1
  idOf[number], numberOf[guildId] = guildId, number
  local guilds = world.journalGuilds
  local last = guilds[#guilds]
  local text = Digits.Text(buf, 1, Put(buf, 0, guildId, ID_WIDTH))
  if last and #last < IDS_TEXT * ID_WIDTH then
    guilds[#guilds] = last .. text
  else
    guilds[#guilds + 1] = text
  end
  return number
end

local function Write(day, flags, minutes, guildId, item, kind, units, price, eventId, tenths)
  local rec = R.rec
  local high = floor(eventId / HIGH)
  local n = Put(rec, 0, flags, 1)
  n = Put(rec, n, minutes, 4)
  n = Put(rec, n, Number(guildId), 2)
  n = Put(rec, n, item, 3)
  n = Put(rec, n, kind, 2)
  n = Put(rec, n, units, 2)
  n = Put(rec, n, price, 5)
  n = Put(rec, n, high, 4)
  n = Put(rec, n, eventId - high * HIGH, 5)
  Put(rec, n, tenths, 6)
  Runs.Add(R, day)
  if holds then
    holds[item] = true
  end
  if not world.journalNewest or day > world.journalNewest then
    world.journalNewest = day
  end
  openDay = nil
end

function Journal.Add(sort, guildId, item, kind, units, price, time, eventId, fair, live)
  local minutes = Saved.Minutes(time)
  local tenths = floor((fair or 0) * 10 + 0.5)
  eventId = eventId or 0
  if not Fits(sort, guildId, item, kind, units, price, minutes, eventId, tenths) then
    return false
  end
  Write(floor(minutes / 1440), sort + (live and LIVE or 0), minutes, guildId, item, kind, units, price, eventId,
    tenths)
  return true
end

local function MinuteAt(place)
  local text, at = Runs.At(R, place)
  return Get4(text, at + 1)
end

function Journal.Open(day)
  local n = Runs.Open(R, day)
  for i = 1, n do                    -- insertion sort, newest first; equal minutes keep the later place first
    local minute, j = MinuteAt(i), i - 1
    while j >= 1 and MinuteAt(order[j]) < minute do
      order[j + 1] = order[j]
      j = j - 1
    end
    order[j + 1] = i
  end
  for i = n + 1, count do
    order[i] = nil
  end
  count, openDay = n, day
  return n
end

function Journal.Read(i)
  local text, at = Runs.At(R, order[i])
  local flags = Get1(text, at)
  local live = flags > LIVE
  return live and flags - LIVE or flags, idOf[Get2(text, at + 5)], Get3(text, at + 7), Get2(text, at + 10),
    Get2(text, at + 12), Get5(text, at + 14), EPOCH + Get4(text, at + 1) * 60,
    Get4(text, at + 19) * HIGH + Get5(text, at + 23), Digits.Get(text, at + 28, 6) / 10, live
end

function Journal.LastBought(item, kind)
  local newest = Journal.Newest()
  if not newest then
    return nil
  end
  for day = newest, newest - Journal.DAYS, -1 do
    for i = 1, Journal.Open(day) do
      local sort, _, bought, boughtKind, units, price = Journal.Read(i)
      if sort == Journal.BOUGHT and bought == item and boughtKind == kind then
        return units, price
      end
    end
  end
  return nil
end

function Journal.Set(i, eventId, fair, live)
  local day = openDay
  local sort, guildId, item, kind, units, price, time = Journal.Read(i)
  local tenths = floor((fair or 0) * 10 + 0.5)
  if not day or not Fits(sort, guildId, item, kind, units, price, Saved.Minutes(time), eventId, tenths) then
    return false
  end
  Runs.Remove(R, order[i])
  Write(day, sort + (live and LIVE or 0), Saved.Minutes(time), guildId, item, kind, units, price, eventId, tenths)
  return true
end

function Journal.Remove(i)
  Runs.Remove(R, order[i])
  openDay = nil
end

-- The items the store holds a record of, walked once a load.
local function Holds()
  holds = {}
  local newest = Journal.Newest()
  for day = newest or 0, (newest or 0) - Journal.DAYS - 1, -1 do
    for i = 1, newest and Runs.Open(R, day) or 0 do
      local text, at = Runs.At(R, i)
      holds[Get3(text, at + 7)] = true
    end
  end
  return holds
end

-- The first record of `from` in the day's run: its place, or nothing.
local function FirstOf(day, from)
  for i = 1, Runs.Open(R, day) do
    local text, at = Runs.At(R, i)
    if Get3(text, at + 7) == from then
      return i, text, at
    end
  end
  return nil
end

function Journal.Move(from, into, raise, most)
  if not (holds or Holds())[from] then
    return 0, 0
  end
  local moved, newest = 0, Journal.Newest()
  for day = newest, newest - Journal.DAYS - 1, -1 do
    local i, text, at = FirstOf(day, from)
    while i and moved < most do
      local flags, minutes, number = Get1(text, at), Get4(text, at + 1), Get2(text, at + 5)
      local kind, units, price = Get2(text, at + 10), Get2(text, at + 12), Get5(text, at + 14)
      local high, low, tenths = Get4(text, at + 19), Get5(text, at + 23), Digits.Get(text, at + 28, 6)
      Runs.Remove(R, i)
      Write(day, flags, minutes, idOf[number], into, kind + raise, units, price, high * HIGH + low, tenths)
      moved = moved + 1
      i, text, at = FirstOf(day, from)
    end
    if moved >= most then
      return moved, 1
    end
  end
  holds[from] = nil
  return moved, 0
end

GM.Journal = Journal
