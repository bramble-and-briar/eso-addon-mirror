-- Stands: where each guild's trader stood, by trader week: this week's place and the eight weeks before it. Capture
-- notes what Smart Trader says (capture/Stands); a guild of a week nothing was noted for has no stand that week.
--
--   Stands.Note(guildId, place, untilTime) -> true or false
--                        keeps the guild's place for the trader week that ends at untilTime (the coming flip, in
--                        seconds). A later week moves every guild's weeks back by the weeks between; a stand of a
--                        week older than the newest kept is refused (false). Noted again in its week, the place
--                        takes the place of the last. A place is cut at 120 bytes. A guild id outside 0 to
--                        5,904,899,999 is refused (false) and written once in the log's `facts` area with its value
--   Stands.Place(guildId, now) -> text   the guild's place this week: nothing where none was noted for the newest
--                        week, or `now` is at or past that week's end
--   Stands.Past(guildId, k) -> text      its place k weeks before the newest week kept (1 to 8); nothing where none
--   Stands.Unread(now, out) -> n   fills `out` with the guilds that have a stand this week (as Place says) and
--                        whose trader was never read, whole or in part (no trader number, or none read): the
--                        traders on record this week that the Scans list as never scanned, in the order kept
--
-- What is saved, at world.stands: { untilHours, places, rows }. `places`: the place texts, each once, a place's
-- number its position; a place no week names is let go as a new week comes in, the numbers given anew. `rows`:
-- texts of at most 1,794 bytes of 23-byte records, a guild each: its id 5 digits, then 9 place numbers of 2 digits
-- (0 none), the newest week first. `untilHours`: the newest week's end, in hours (Saved.Hours). A store of another
-- shape is let go as the tree opens (one log line).
local GM = GuildMarket
local Log = GM.Log
local Digits = GM.Digits
local Saved = GM.Saved
local Traders = GM.Traders

local Stands = {}

local floor, sub = math.floor, string.sub
local Get2, Get5, Put = Digits.Get2, Digits.Get5, Digits.Put

local WEEKS = 9                -- this week and the eight before it
local ID = 5                   -- a guild id's digits: 5,904,899,999 holds every 32-bit id
local SIZE = ID + 2 * WEEKS
local ROW_MOST = 78 * SIZE
local PLACE_MOST = 120
local WEEK_HOURS = 7 * 24

local store = nil
local buf = {}

local function Sound(s)
  if type(s) ~= "table" or type(s.untilHours) ~= "number" or type(s.places) ~= "table" or type(s.rows) ~= "table" then
    return false
  end
  for _, text in pairs(s.places) do
    if type(text) ~= "string" or #text > PLACE_MOST then
      return false
    end
  end
  for _, text in pairs(s.rows) do
    if type(text) ~= "string" or #text % SIZE ~= 0 or #text > ROW_MOST then
      return false
    end
  end
  return #s.places < Digits.Most(2)
end

Saved.Part("stands", function()
  return true
end, function(w)
  if w.stands ~= nil and not Sound(w.stands) then
    Log.Add("saved", "the traders' stands had another shape and are let go")
    w.stands = nil
  end
  w.stands = w.stands or { untilHours = 0, places = {}, rows = {} }
  store = w.stands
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

local function PlaceNumber(place)
  local places = store.places
  for n = 1, #places do
    if places[n] == place then
      return n
    end
  end
  places[#places + 1] = place
  return #places
end

-- Every record moved back by `weeks`, and the places no week names let go and numbered anew.
local function Roll(weeks)
  local places, used, number = store.places, {}, {}
  local rows, last = {}, nil
  for k = 1, #store.rows do
    local text = store.rows[k]
    for at = 1, #text, SIZE do
      local n = Put(buf, 0, Get5(text, at), ID)
      for week = 1, WEEKS do
        local from = week - weeks
        local place = from >= 1 and Get2(text, at + ID + (from - 1) * 2) or 0
        if place > 0 and not number[place] then
          used[#used + 1] = places[place]
          number[place] = #used
        end
        n = Put(buf, n, place > 0 and number[place] or 0, 2)
      end
      local record = Digits.Text(buf, 1, n)
      if last and #last + SIZE <= ROW_MOST then
        last = last .. record
        rows[#rows] = last
      else
        last = record
        rows[#rows + 1] = last
      end
    end
  end
  store.places, store.rows = used, rows
end

function Stands.Note(guildId, place, untilTime)
  if not Digits.Fits(guildId, ID) then
    Log.Once("stand guild id", "facts", "a stand was refused: its guild id %s has no place in the record", tostring(guildId))
    return false
  end
  local hours = Saved.Hours(untilTime)
  if hours < store.untilHours or type(place) ~= "string" or place == "" then
    return false
  end
  if hours > store.untilHours then
    if store.untilHours > 0 then
      Roll(floor((hours - store.untilHours) / WEEK_HOURS + 0.5))
    end
    store.untilHours = hours
  end
  place = sub(place, 1, PLACE_MOST)
  local number = PlaceNumber(place)
  local text, at, k = Find(guildId)
  if text then
    Put(buf, 0, number, 2)
    store.rows[k] = sub(text, 1, at + ID - 1) .. Digits.Text(buf, 1, 2) .. sub(text, at + ID + 2)
    return true
  end
  local n = Put(buf, 0, guildId, ID)
  n = Put(buf, n, number, 2)
  for _ = 2, WEEKS do
    n = Put(buf, n, 0, 2)
  end
  local rows = store.rows
  local record = Digits.Text(buf, 1, n)
  if #rows > 0 and #rows[#rows] + SIZE <= ROW_MOST then
    rows[#rows] = rows[#rows] .. record
  else
    rows[#rows + 1] = record
  end
  return true
end

local function At(guildId, week)
  local text, at = Find(guildId)
  local number = text and Get2(text, at + ID + (week - 1) * 2) or 0
  return number > 0 and store.places[number] or nil
end

function Stands.Place(guildId, now)
  if store.untilHours == 0 or now >= Saved.OfHours(store.untilHours) then
    return nil
  end
  return At(guildId, 1)
end

function Stands.Past(guildId, k)
  if type(k) ~= "number" or k < 1 or k >= WEEKS then
    return nil
  end
  return At(guildId, k + 1)
end

function Stands.Unread(now, out)
  if store.untilHours == 0 or now >= Saved.OfHours(store.untilHours) then
    return 0
  end
  local n, rows = 0, store.rows
  for k = 1, #rows do
    local text = rows[k]
    for at = 1, #text, SIZE do
      if Get2(text, at + ID) > 0 then
        local guildId = Get5(text, at)
        local trader = Traders.Number(guildId)
        local _, read = 0, 0
        if trader then
          _, read = Traders.Info(trader)
        end
        if read == 0 then
          n = n + 1
          out[n] = guildId
        end
      end
    end
  end
  return n
end

GM.Stands = Stands
