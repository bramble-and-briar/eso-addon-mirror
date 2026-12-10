-- Traders: each trader seen: its guild, when it was read, its counts, the counts of each whole read against the
-- one before, what each partial read since covered, a search's sightings, and the items it lists.
--
--   Traders.Count()                     how many traders
--   Traders.Number(guildId)             the trader's number (its place in the list), or nothing; no garbage
--   Traders.Resolve(guildId, name)      the same, adding the trader where it is new (nothing past 8,099 traders;
--                                       that refusal is written once in the log's `facts` area with the guild id)
--   Traders.Guild(trader) -> guildId, name
--   Traders.SetPlace(trader, text)      keeps where the trader stands, as the caller words it (cut at 60 bytes);
--                                       nothing handed in lets the place go
--   Traders.Place(trader)               that text; nothing where none was handed in
--   Traders.Info(trader) -> whole, read, listings, items, sellers, shed
--                                       when it was last read whole and last read at all (seconds; 0 never), how
--                                       many listings, items and sellers it has, and how many of its listings
--                                       upkeep shed since the last whole read (they had run out: the next
--                                       whole read counts them as there before and lapsed)
--   Traders.Counted(trader, listings, items, sellers)   adds to the three counts (a negative number takes away)
--   Traders.AddShed(trader, count)      adds to the shed count
--   Traders.Whole(proof, trader, now) -> true or false
--                                       notes a whole read: its time, the shed count back to 0, the partial reads
--                                       let go. Only with the proof of a whole read (Saved.Whole)
--   Traders.AddLine(proof, trader, at, window, before, stayed, went, lapsed, new, flags, likely) -> true or false
--                                       keeps a whole read's counts against the known listings at its start: the
--                                       window in hours since the read before, how many were known before, stayed,
--                                       went, lapsed, were new, and of those that went how many likely sold.
--                                       Only with the proof. The newest 40 are kept; a count is held at 8,099
--   Traders.Lines(trader) -> n ; Traders.Line(trader, i) -> at, window, before, stayed, went, lapsed, new, flags, likely
--                                       line 1 is the newest. Flags: Traders.OLD_PARTIAL (1: no whole read stood
--                                       before it, or partial reads added since), Traders.TIMES_OFF (4: the ends
--                                       were not gone by)
--   Traders.AddPartial(trader, at, since, shown)
--                                       keeps a partial read: when, the time since which every listing put up
--                                       was shown (0: nothing certain), how many it showed. The newest 20
--   Traders.Partials(trader) -> n ; Traders.Partial(trader, i) -> at, since, shown      1 is the newest
--   Traders.DropPartial(trader, at)     lets the newest partial read go where it is the one kept at `at` (a read
--                                       taken up again: its two goes are one read)
--   Traders.Sighted(trader, item, at, lowest)
--                                       keeps a search's sighting of an item: when, and the lowest price for one.
--                                       One for each item, the newest 100
--   Traders.Sightings(trader) -> n ; Traders.Sighting(trader, i) -> item, at, lowest    1 is the newest
--   Traders.Items(trader, out) -> n     fills `out` with the items the trader lists; an item can be there twice
--   Traders.ItemsOf(trader, t, out, n) -> n or nothing
--                                       the same, one text of the list at a time: the items of its t-th text put
--                                       into `out` after its n-th, and the count; nothing past its last text
--   Traders.AddItems(trader, items, n)  adds the first n items of a list (a page's new ones) as one text
--   Traders.SetItems(proof, trader, items, n) -> true or false, how many different items
--                                       writes the whole list anew from the first n of `items`: only with the proof
--   Traders.Drop(trader)                a trader no longer read: its counts, lines and lists are emptied; the
--                                       number stays its own
--
-- What is saved, at world.traders: a list by trader number of
--   { id, name, place, whole, read, n, ni, ns, shed, lines, partial, seen, list, extra }
--   lines    one text of 19-byte lines, newest last: when 4 digits (minutes since 2026), window 2, before 2,
--            stayed 2, went 2, lapsed 2, new 2, flags 1, likely 2
--   partial  one text of 10-byte lines, newest last: when 4 (minutes), since 4 (minutes; 0 none), shown 2
--   seen     one text of 12-byte sightings, newest last: item 3, when 4 (minutes), lowest price for one 5
--   list     texts of at most 1,500 bytes holding the items in rising order: the first of each text whole (3
--            digits), then for each next item its distance from the one before in 1 digit (1 to 88), or the
--            digit 89 and the item whole
--   extra    texts of 3-digit items added since the list was written whole, one text for each AddItems
local GM = GuildMarket
local Log = GM.Log
local Digits = GM.Digits
local Saved = GM.Saved

local Traders = {}

local Get1, Get2, Get3, Get4, Get5, Put, TextOf = Digits.Get1, Digits.Get2, Digits.Get3, Digits.Get4, Digits.Get5,
  Digits.Put, Digits.Text
local sub, sort = string.sub, table.sort
local EPOCH = Saved.EPOCH

Traders.OLD_PARTIAL, Traders.TIMES_OFF = 1, 4

local LINE, LINES_MOST = 19, 40
local PARTIAL, PARTIALS_MOST = 10, 20
local SIGHT, SIGHTS_MOST = 12, 100
local LIST_BYTES = 1500
local FAR = 89                -- in a list: the next item is written whole
local MOST2 = Digits.Most(2)

local traders = nil           -- world.traders
local byGuild = {}            -- guild id -> trader number
local buf = {}                -- one record's or one list text's bytes
local sorted = {}             -- a list being written whole

Saved.Part("traders", function(world)
  if world.traders ~= nil and type(world.traders) ~= "table" then
    return false
  end
  for _, record in pairs(world.traders or {}) do
    if type(record) ~= "table" or type(record.id) ~= "number" or type(record.lines) ~= "string"
        or type(record.partial) ~= "string" or type(record.seen) ~= "string" or type(record.list) ~= "table"
        or type(record.extra) ~= "table" then
      return false
    end
  end
  return true
end, function(world)
  world.traders = world.traders or {}
  traders = world.traders
  byGuild = {}
  local number = 1
  while traders[number] do
    byGuild[traders[number].id] = number
    number = number + 1
  end
end)

function Traders.Count()
  return #traders
end

function Traders.Number(guildId)
  return byGuild[guildId]
end

function Traders.Resolve(guildId, name)
  local number = byGuild[guildId]
  if number then
    return number
  end
  number = #traders + 1
  if number > MOST2 then
    Log.Once("trader past the most", "facts", "a trader was refused: the guild %s would be trader %s, past 8,099",
      tostring(guildId), tostring(number))
    return nil
  end
  traders[number] = {
    id = guildId, name = sub(tostring(name or ""), 1, 60), whole = 0, read = 0, n = 0, ni = 0, ns = 0, shed = 0,
    lines = "", partial = "", seen = "", list = {}, extra = {},
  }
  byGuild[guildId] = number
  return number
end

function Traders.Guild(trader)
  local record = traders[trader]
  return record.id, record.name
end

function Traders.SetPlace(trader, text)
  traders[trader].place = text ~= nil and sub(tostring(text), 1, 60) or nil
end

function Traders.Place(trader)
  return traders[trader].place
end

function Traders.Info(trader)
  local record = traders[trader]
  return record.whole, record.read, record.n, record.ni, record.ns, record.shed
end

function Traders.Counted(trader, listings, items, sellers)
  local record = traders[trader]
  record.n, record.ni, record.ns = record.n + listings, record.ni + items, record.ns + sellers
end

function Traders.AddShed(trader, count)
  local record = traders[trader]
  record.shed = record.shed + count
end

function Traders.Whole(proof, trader, now)
  if not Saved.IsWhole(proof) then
    return false
  end
  local record = traders[trader]
  record.whole, record.read, record.shed, record.partial = now, now, 0, ""
  return true
end

-- A count as a line keeps it: whole, from 0 to 8,099.
local function Count(value)
  if value < 0 then
    return 0
  end
  return value < MOST2 and math.floor(value) or MOST2
end

-- `text` with the n bytes of buf added at its end, cut to its newest `most` records of `width` bytes.
local function Appended(text, n, width, most)
  text = text .. TextOf(buf, 1, n)
  if #text > width * most then
    text = sub(text, #text - width * most + 1)
  end
  return text
end

function Traders.AddLine(proof, trader, at, window, before, stayed, went, lapsed, new, flags, likely)
  if not Saved.IsWhole(proof) then
    return false
  end
  local n = Put(buf, 0, Saved.Minutes(at), 4)
  n = Put(buf, n, Count(window), 2)
  n = Put(buf, n, Count(before), 2)
  n = Put(buf, n, Count(stayed), 2)
  n = Put(buf, n, Count(went), 2)
  n = Put(buf, n, Count(lapsed), 2)
  n = Put(buf, n, Count(new), 2)
  n = Put(buf, n, flags, 1)
  n = Put(buf, n, Count(likely), 2)
  local record = traders[trader]
  record.lines = Appended(record.lines, n, LINE, LINES_MOST)
  return true
end

function Traders.Lines(trader)
  return #traders[trader].lines / LINE
end

function Traders.Line(trader, i)
  local text = traders[trader].lines
  local at = #text - i * LINE + 1
  return EPOCH + Get4(text, at) * 60, Get2(text, at + 4), Get2(text, at + 6), Get2(text, at + 8), Get2(text, at + 10),
    Get2(text, at + 12), Get2(text, at + 14), Get1(text, at + 16), Get2(text, at + 17)
end

function Traders.DropPartial(trader, at)
  local record = traders[trader]
  local text = record.partial
  if #text >= PARTIAL and Get4(text, #text - PARTIAL + 1) == Saved.Minutes(at) then
    record.partial = sub(text, 1, #text - PARTIAL)
  end
end

function Traders.AddPartial(trader, at, since, shown)
  local n = Put(buf, 0, Saved.Minutes(at), 4)
  n = Put(buf, n, since > 0 and Saved.Minutes(since) or 0, 4)
  n = Put(buf, n, Count(shown), 2)
  local record = traders[trader]
  record.partial = Appended(record.partial, n, PARTIAL, PARTIALS_MOST)
  record.read = at
end

function Traders.Partials(trader)
  return #traders[trader].partial / PARTIAL
end

function Traders.Partial(trader, i)
  local text = traders[trader].partial
  local at = #text - i * PARTIAL + 1
  local since = Get4(text, at + 4)
  return EPOCH + Get4(text, at) * 60, since > 0 and EPOCH + since * 60 or 0, Get2(text, at + 8)
end

function Traders.Sighted(trader, item, at, lowest)
  local record = traders[trader]
  local text = record.seen
  for place = 1, #text, SIGHT do
    if Get3(text, place) == item then
      text = sub(text, 1, place - 1) .. sub(text, place + SIGHT)
      break
    end
  end
  local n = Put(buf, 0, item, 3)
  n = Put(buf, n, Saved.Minutes(at), 4)
  n = Put(buf, n, lowest < Digits.Most(5) and math.floor(lowest) or Digits.Most(5), 5)
  record.seen = Appended(text, n, SIGHT, SIGHTS_MOST)
end

function Traders.Sightings(trader)
  return #traders[trader].seen / SIGHT
end

function Traders.Sighting(trader, i)
  local text = traders[trader].seen
  local at = #text - i * SIGHT + 1
  return Get3(text, at), EPOCH + Get4(text, at + 3) * 60, Get5(text, at + 7)
end

function Traders.ItemsOf(trader, t, out, n)
  local record = traders[trader]
  local list, extra = record.list, record.extra
  local text = list[t]
  if text then
    local item, at, len = Get3(text, 1), 4, #text
    n = n + 1
    out[n] = item
    while at <= len do
      local step = Get1(text, at)
      if step == FAR then
        item = Get3(text, at + 1)
        at = at + 4
      else
        item = item + step
        at = at + 1
      end
      n = n + 1
      out[n] = item
    end
    return n
  end
  text = extra[t - #list]
  if not text then
    return nil
  end
  for at = 1, #text, 3 do
    n = n + 1
    out[n] = Get3(text, at)
  end
  return n
end

function Traders.Items(trader, out)
  local n, t = 0, 1
  local more = Traders.ItemsOf(trader, t, out, n)
  while more do
    n, t = more, t + 1
    more = Traders.ItemsOf(trader, t, out, n)
  end
  return n
end

function Traders.AddItems(trader, items, n)
  local record = traders[trader]
  if n < 1 or not record then
    return
  end
  local extra = record.extra
  local size = 0
  for i = 1, n do
    size = Put(buf, size, items[i], 3)
    if size >= LIST_BYTES or i == n then
      extra[#extra + 1] = TextOf(buf, 1, size)
      size = 0
    end
  end
end

function Traders.SetItems(proof, trader, items, n)
  if not Saved.IsWhole(proof) then
    return false
  end
  for i = 1, n do
    sorted[i] = items[i]
  end
  local stale = n + 1
  while sorted[stale] do
    sorted[stale] = nil
    stale = stale + 1
  end
  sort(sorted)
  local list, texts, size, last, different = {}, 0, 0, nil, 0
  for i = 1, n do
    local item = sorted[i]
    if item ~= last then
      different = different + 1
      if size == 0 or item - last > FAR - 1 then
        if size > 0 then
          size = Put(buf, size, FAR, 1)
        end
        size = Put(buf, size, item, 3)
      else
        size = Put(buf, size, item - last, 1)
      end
      last = item
      if size >= LIST_BYTES then
        texts = texts + 1
        list[texts] = TextOf(buf, 1, size)
        size = 0
      end
    end
  end
  if size > 0 then
    list[texts + 1] = TextOf(buf, 1, size)
  end
  local record = traders[trader]
  record.list, record.extra = list, {}
  return true, different
end

function Traders.Drop(trader)
  local record = traders[trader]
  record.whole, record.read, record.n, record.ni, record.ns, record.shed = 0, 0, 0, 0, 0, 0
  record.lines, record.partial, record.seen, record.list, record.extra = "", "", "", {}, {}
end

GM.Traders = Traders
