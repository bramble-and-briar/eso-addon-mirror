-- HistoryHeld: the days of each of his guilds' sales the add-on has read and kept, saved so that a UI load and a
-- restart of the game keep them; what the history reader asks for is named from them, so what is held is never
-- asked for again.
--
--   HistoryHeld.Grow(guildId)     what the game holds of the guild joins the days read, once every event it holds of
--                                 the guild has been read (History.Pending): the stretch it holds up to date
--                                 (GuildHistory.Gapless, which also says the days read reach the present), and each
--                                 range it holds without a hole that meets a stretch held
--   HistoryHeld.Days(guildId) -> days   how many of the last 28 days are held (a fraction)
--   HistoryHeld.Whole(guildId)    the newest stretch held reaches the present and goes back 28 days
--   HistoryHeld.Want(guildId) -> newestId, oldestId, newestTime, oldestTime, floor, top, gapId
--                                 what the guild lacks next (below); a nil newestTime where nothing is left to ask
--   HistoryHeld.Skip(guildId, gapId)   the gap the game answered with nothing twice is held for this session
--   HistoryHeld.HoldWindow(guildId, top, floor, gapId)   the game said what was asked is all held: it joins
--   HistoryHeld.Keep(mine)        only the guilds mine(guildId) says are his keep their days read (a guild he is in
--                                 no more: its days read go)
--
-- Saved in the world, the days read: historyHeld[guild id] = { newest id, newest time, oldest id, oldest time, ... }:
-- the stretches of the guild's sales the add-on has read with no sale missing, newest first, none overlapping, at
-- most STRETCHES_MOST, none wholly older than 28 days. An oldest id of 0 is the game's word that nothing older is
-- missing down to that time (a window to 28 days back all held). A stretch is the game's: the stretch it holds up to
-- date (GuildHistory.Gapless), a range it holds without a hole that meets a stretch held, or a window it said is
-- all held; each taken only once every event the game holds of the guild has been read (History.Pending).
local heldOf = {}
local STRETCHES_MOST = 40
-- Where what is held reaches the present, this session (present[id]: the game holds it up to date, or said the
-- window up to now is all held).
local GM = GuildMarket
local Clock = GM.Clock
local Saved = GM.Saved
local GuildHistory = GM.GuildHistory
local History = GM.History

local HistoryHeld = {}

local KEPT_S = 28 * 86400
local present = {}

Saved.Part("history held", function(w)
  local held = w.historyHeld
  if held ~= nil and type(held) ~= "table" then
    return false
  end
  for id, s in pairs(held or {}) do
    if type(id) ~= "number" or type(s) ~= "table" or #s % 4 ~= 0 then
      return false
    end
    for k = 1, #s do
      if type(s[k]) ~= "number" then
        return false
      end
    end
  end
  return true
end, function(w)
  w.historyHeld = w.historyHeld or {}
  heldOf = w.historyHeld
end)

-- The days read (heldOf, above): a stretch is added, joined with every stretch whose ids it overlaps; the oldest go
-- past STRETCHES_MOST, and any wholly older than 28 days. In place: no table is made but a guild's first.
local function Hold(guildId, newestId, newestTime, oldestId, oldestTime)
  local s = heldOf[guildId]
  if not s then
    s = {}
    heldOf[guildId] = s
  end
  local n, at = #s, 1
  while at <= n do
    if s[at + 2] <= newestId and oldestId <= s[at] then           -- (ids overlap: one stretch with no sale missing)
      if s[at] > newestId then
        newestId, newestTime = s[at], s[at + 1]
      end
      if s[at + 2] < oldestId then
        oldestId, oldestTime = s[at + 2], s[at + 3]
      end
      for k = at, n - 4 do
        s[k] = s[k + 4]
      end
      s[n - 3], s[n - 2], s[n - 1], s[n] = nil, nil, nil, nil
      n = n - 4
    else
      at = at + 4
    end
  end
  at = 1
  while at <= n and s[at] > newestId do
    at = at + 4
  end
  for k = n, at, -1 do
    s[k + 4] = s[k]
  end
  s[at], s[at + 1], s[at + 2], s[at + 3] = newestId, newestTime, oldestId, oldestTime
  n = n + 4
  local floor = Clock.Seconds() - KEPT_S
  while n > 0 and (n > STRETCHES_MOST * 4 or s[n - 2] < floor) do
    s[n - 3], s[n - 2], s[n - 1], s[n] = nil, nil, nil, nil
    n = n - 4
  end
end

-- Whether the ids newestId to oldestId overlap a stretch held.
local function Meets(s, newestId, oldestId)
  for at = 1, #s, 4 do
    if s[at + 2] <= newestId and oldestId <= s[at] then
      return true
    end
  end
  return false
end

-- What the game holds of the guild, taken into the days read once all of it has been read: the stretch it holds up
-- to date, and each range it holds without a hole that meets a stretch held. Also whether what is held reaches the
-- present.
local function Grow(guildId)
  if History.Pending(guildId) or GuildHistory.Count(guildId) == 0 then
    return
  end
  local gaplessTime, gaplessId = GuildHistory.Gapless(guildId)
  if gaplessId then
    Hold(guildId, GuildHistory.Id(guildId, 1), GuildHistory.Time(guildId, 1), gaplessId, gaplessTime)
    present[guildId] = true
  end
  local s = heldOf[guildId]
  if s and s[1] then
    for k = 1, GuildHistory.RangeCount(guildId) do
      local newestTime, oldestTime, newestId, oldestId = GuildHistory.Span(guildId, k)
      if Meets(s, newestId, oldestId) then
        Hold(guildId, newestId, newestTime, oldestId, oldestTime)
      end
    end
  end
end

-- How many of the last 28 days the add-on holds of the guild: the days its stretches read span, the newest counted
-- up to now where it reaches the present.
local function Days(guildId)
  local s = heldOf[guildId]
  if not s or not s[1] then
    return 0
  end
  local now = Clock.Seconds()
  local floor, sum = now - KEPT_S, 0
  for at = 1, #s, 4 do
    local top, low = at == 1 and present[guildId] and now or s[at + 1], s[at + 3]
    if low < floor then
      low = floor
    end
    if top > low then
      sum = sum + top - low
    end
  end
  return math.min(KEPT_S, sum) / 86400
end

-- Whole: the newest stretch held reaches the present and goes back 28 days.
local function Whole(guildId)
  local s = heldOf[guildId]
  return present[guildId] == true and s ~= nil and s[1] ~= nil and s[4] <= Clock.Seconds() - KEPT_S
end

-- The window of the next ask, named from the days read: where they do not reach the present, from now down to the
-- newest sale held (or 28 days back); else the gap below the newest stretch held, down to the stretch below it (or
-- 28 days back). A gap the game answered with nothing twice is held for the session (Skip): the next is the gap below
-- the next stretch. What the add-on holds is never asked for again. Each end overlaps what is held by a second, as
-- LibHistoire's requests do (GuildHistoryCacheCategory.lua:254-257), so that the answer meets the sales held on
-- either side. Asked of the guild's one request: where the window reaches the present, with no ids (the request
-- pages down from the present, as the game's own first ask does); else with the ids of the sales held at the gap's
-- two ends (the oldest of the stretch above, the newest of the next or none), as the game's own screen asks its one
-- request to fill a gap. Returns the ids to ask with, the window's newest and oldest time, whether it reaches 28
-- days back, whether it reaches the present, and the id that names the gap for Skip and HoldWindow; nothing (a nil
-- newest time) where every gap is held for the session.
local skip = {}         -- this session, per guild: the gaps below a stretch whose oldest id is at or above it are held
local function Want(guildId)
  local now = Clock.Seconds()
  local floor = now - KEPT_S
  local s, below = heldOf[guildId], skip[guildId]
  if not below and (not present[guildId] or not s or not s[1]) then
    local oldest = s and s[1] and s[2] - 1 or floor
    if oldest < floor then
      oldest = floor
    end
    return nil, nil, now, oldest, oldest == floor, true, math.huge
  end
  for at = 1, s and #s or 0, 4 do
    local id = s[at + 2]
    if id ~= 0 and id < (below or math.huge) and s[at + 3] > floor then
      local oldest = s[at + 4] and s[at + 5] - 1 or floor
      if oldest < floor then
        oldest = floor
      end
      return id, s[at + 4], s[at + 3] + 1, oldest, oldest == floor, false, id
    end
  end
  return nil
end

-- The gap Want named by id is held for the session: the game answered it with nothing twice.
function HistoryHeld.Skip(guildId, id)
  skip[guildId] = id
end

-- The game said the window asked is all held, and all it holds is read: the window joins the days read. The top
-- window (from the present, so held up to now whatever the time of its newest sale) or, by id, the gap below the stretch whose oldest id it is; down to 28 days back where
-- the window reached it.
local function HoldWindow(guildId, top, floor, id)
  local s = heldOf[guildId]
  local floorTime = Clock.Seconds() - KEPT_S
  if top then
    local low = floor and 0 or s and s[1]
    if not low then
      return
    end
    local count = GuildHistory.Count(guildId)
    Hold(guildId, count > 0 and GuildHistory.Id(guildId, 1) or low, Clock.Seconds(), low, floor and floorTime or s[2])
    present[guildId] = true
    return
  end
  for at = 1, s and #s or 0, 4 do
    if s[at + 2] == id then
      local next = not floor and s[at + 4]
      Hold(guildId, s[at], s[at + 1], next and s[at + 6] or 0, next and s[at + 7] or floorTime)
      return
    end
  end
end

local function Forget(guildId)
  heldOf[guildId], present[guildId], skip[guildId] = nil, nil, nil
end

function HistoryHeld.Keep(mine)
  for guildId in pairs(heldOf) do
    if not mine(guildId) then
      Forget(guildId)
    end
  end
end

HistoryHeld.Grow, HistoryHeld.Days, HistoryHeld.Whole, HistoryHeld.Want = Grow, Days, Whole, Want
HistoryHeld.HoldWindow = HoldWindow

GM.HistoryHeld = HistoryHeld
