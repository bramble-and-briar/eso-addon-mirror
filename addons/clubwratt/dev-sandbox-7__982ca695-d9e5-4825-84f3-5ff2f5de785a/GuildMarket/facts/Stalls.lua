-- Stalls: whom each guild hired as its trader and how many members it counted, by trader week, as Smart Trader
-- gives them (game/SmartTrader.Guild), kept for later: a stall's volume by its hired trader (James: "certain stalls
-- people go to first in that district") and a store's size by its members. The hired trader is read by a stall's sell
-- rate and the Stalls' Stall cell (docs/METRICS.md 6.12, 7.3); the members by nothing yet.
--
--   Stalls.Note(guildId, hired, members, untilTime) -> true or false   the guild's of the trader week that ends at
--                                 untilTime (Stands.Note's): the hired trader's name (nothing: not known) and its
--                                 member count (nothing: not known; held at 8,099). False: refused (no week, an
--                                 older week than the newest kept, an id with no place, no room for a new name)
--   Stalls.Of(guildId, k) -> hired, members   k weeks before the newest week kept (0 for it, to 8); nothing for
--                                 either not known
--   Stalls.Hired(guildId, now) -> hired         the trader it hired in the week `now` falls in; nothing where not
--                                 known
--   Stalls.Weeks(now, out, each) -> n   for each guild with a record kept, in the order kept: fills out[1] with the
--                                 number of the trader it hired this week (the week `now` falls in) and out[k + 1]
--                                 with that of k weeks before (to 8), 0 where none was noted, and calls
--                                 each(guildId). Counted from `now`'s week, as Stands.Weeks. A hired trader's number
--                                 stands for its name for good, so two guilds of one number hired one trader: they
--                                 held one stall. One walk; n the guilds walked
--   Stalls.Version() -> a count that rises whenever what is kept moved
--
-- What is saved, at world.stalls: { untilHours, names, rows }. `names`: the hired traders' names, each once, a
-- name's number its position (the game's traders are a fixed few hundred). `rows`: texts of at most 1,763 bytes of
-- 41-byte records, a guild each: its id 5 digits, then 9 weeks of (name number 2 digits, members 2 digits; 0 none),
-- the newest week first, as Stands' weeks. `untilHours`: the newest week's end (Saved.Hours). A store of another
-- shape is let go as the tree opens (one log line). 41 bytes a guild, and each name once (about 15 bytes).
local GM = GuildMarket
local Log = GM.Log
local Digits = GM.Digits
local Saved = GM.Saved

local Stalls = {}

local floor, sub = math.floor, string.sub
local Get2, Get5, Put = Digits.Get2, Digits.Get5, Digits.Put

local WEEKS, ID = 9, 5
local SIZE = ID + 4 * WEEKS
local ROW_MOST = 43 * SIZE
local NAME_MOST = 60
local WEEK_HOURS = 7 * 24
local MOST2 = Digits.Most(2)

local store = nil
local buf = {}
local version = 0

local function Sound(s)
  if type(s) ~= "table" or type(s.untilHours) ~= "number" or type(s.names) ~= "table" or type(s.rows) ~= "table" then
    return false
  end
  for _, text in pairs(s.names) do
    if type(text) ~= "string" or #text > NAME_MOST then
      return false
    end
  end
  for _, text in pairs(s.rows) do
    if type(text) ~= "string" or #text % SIZE ~= 0 or #text > ROW_MOST then
      return false
    end
  end
  return #s.names < MOST2
end

Saved.Part("stalls", function()
  return true
end, function(w)
  if w.stalls ~= nil and not Sound(w.stalls) then
    Log.Add("saved D01", "the traders' stalls had another shape and are let go")
    w.stalls = nil
  end
  w.stalls = w.stalls or { untilHours = 0, names = {}, rows = {} }
  store, version = w.stalls, version + 1
end)

-- The guild's record: its text, where it begins and the text's place in `rows`; nothing where it has none.
local function Find(guildId)
  local rows = store.rows
  for k = 1, #rows do
    local text = rows[k]
    for at = 1, #text, SIZE do
      if Get5(text, at) == guildId then
        return text, at, k
      end
    end
  end
  return nil
end

-- Every record moved back by `weeks`: its newest weeks empty.
local function Roll(weeks)
  for k = 1, #store.rows do
    local text, parts = store.rows[k], {}
    for at = 1, #text, SIZE do
      local n = Put(buf, 0, Get5(text, at), ID)
      for week = 1, WEEKS do
        local from = week - weeks
        n = Put(buf, n, from >= 1 and Get2(text, at + ID + (from - 1) * 4) or 0, 2)
        n = Put(buf, n, from >= 1 and Get2(text, at + ID + (from - 1) * 4 + 2) or 0, 2)
      end
      parts[#parts + 1] = Digits.Text(buf, 1, n)
    end
    store.rows[k] = table.concat(parts)
  end
end

local function NameNumber(name)
  local names = store.names
  for n = 1, #names do
    if names[n] == name then
      return n
    end
  end
  if #names + 1 >= MOST2 then
    return nil
  end
  names[#names + 1] = name
  return #names
end

function Stalls.Note(guildId, hired, members, untilTime)
  local hours = untilTime and Saved.Hours(untilTime)
  if not hours or not Digits.Fits(guildId, ID) or hours < store.untilHours then
    return false
  end
  local number = type(hired) == "string" and hired ~= "" and NameNumber(sub(hired, 1, NAME_MOST)) or 0
  if not number then
    Log.Once("stall names full", "facts A01", "a hired trader's name was refused: the names kept are full")
    return false
  end
  if hours > store.untilHours then
    if store.untilHours > 0 then
      Roll(floor((hours - store.untilHours) / WEEK_HOURS + 0.5))
    end
    store.untilHours, version = hours, version + 1
  end
  local count = type(members) == "number" and members > 0 and (members < MOST2 and floor(members) or MOST2) or 0
  local n = Put(buf, 0, number, 2)
  n = Put(buf, n, count, 2)
  local week = Digits.Text(buf, 1, n)
  local text, at, k = Find(guildId)
  if text then
    if sub(text, at + ID, at + ID + 3) ~= week then
      store.rows[k], version = sub(text, 1, at + ID - 1) .. week .. sub(text, at + ID + 4), version + 1
    end
    return true
  end
  version = version + 1
  n = Put(buf, 0, guildId, ID)
  for _ = 1, 4 * (WEEKS - 1) do
    n = Put(buf, n, 0, 1)
  end
  local record = Digits.Text(buf, 1, ID) .. week .. Digits.Text(buf, ID + 1, n)
  local rows = store.rows
  if #rows > 0 and #rows[#rows] + SIZE <= ROW_MOST then
    rows[#rows] = rows[#rows] .. record
  else
    rows[#rows + 1] = record
  end
  return true
end

function Stalls.Of(guildId, k)
  local text, at = Find(guildId)
  if not text or k < 0 or k >= WEEKS then
    return nil
  end
  local number, members = Get2(text, at + ID + k * 4), Get2(text, at + ID + k * 4 + 2)
  return number > 0 and store.names[number] or nil, members > 0 and members or nil
end

-- How many weeks the week `now` falls in lies past the newest week kept (0: it is that week).
local function Shift(now)
  local ends = Saved.OfHours(store.untilHours)
  return now >= ends and floor((now - ends) / (WEEK_HOURS * 3600)) + 1 or 0
end

function Stalls.Hired(guildId, now)
  if store.untilHours == 0 then
    return nil
  end
  return (Stalls.Of(guildId, -Shift(now)))
end

function Stalls.Weeks(now, out, each)
  if store.untilHours == 0 then
    return 0
  end
  local shift, n, rows = Shift(now), 0, store.rows
  for k = 1, #rows do
    local text = rows[k]
    for at = 1, #text, SIZE do
      for week = 1, WEEKS do
        local kept = week - shift
        out[week] = kept >= 1 and Get2(text, at + ID + (kept - 1) * 4) or 0
      end
      n = n + 1
      each(Get5(text, at))
    end
  end
  return n
end

function Stalls.Version()
  return version
end

GM.Stalls = Stalls
