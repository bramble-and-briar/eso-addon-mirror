-- HistoryHeld: the days of each of his guilds' sales the add-on has read and kept, saved so that a UI load and a
-- restart of the game keep them. They are made from what the game holds alone: the add-on asks the game for nothing
-- here.
--
--   HistoryHeld.Grow(guildId)     what the game holds of the guild joins the days read, once every event it holds of
--                                 the guild has been read (History.Pending): the stretch it holds up to date
--                                 (GuildHistory.Gapless), and each range it holds without a hole that meets a stretch
--                                 held. Also as the reading job has read a guild (History.READ)
--   HistoryHeld.Days(guildId) -> days   how many of the last 28 days are held (a fraction)
--   HistoryHeld.Whole(guildId)    the newest stretch held reaches the present and goes back 28 days; or the game
--                                 answered an ask of the guild holding no sale of it, less than 28 days ago, and
--                                 holds none now (below)
--   HistoryHeld.Joined(guildId)   the days read run down from the present with no gap among them: the newest
--                                 stretch held reaches the present, and no other stretch of the days kept lies
--                                 below it (what is asked of a guild that rests, where the game is asked). A
--                                 guild he was away from is not joined: its newest sales stand apart from the
--                                 days he held, those made meanwhile missing between. A guild with no sale
--                                 (below) is joined once the game has answered so in this UI load
--
-- Whether the newest stretch held reaches the present (Present) is the game's word each time it is asked, never a
-- flag kept: the guild is his, the game says it holds the guild's sales up to date
-- (DoesGuildHistoryEventCategoryHaveUpToDateEvents, which the game's own screen asks before each of its requests,
-- guildhistory_shared.lua:270) and its stretch up to date meets the newest stretch held. So a guild he leaves, a
-- reset of its history by the game, a restart of the game, or a sale the server has that the client was never sent
-- make it whole no more at once.
-- A guild with no sale. Where the game answers an ask of a guild (any ask: the fill's, the game's own screen's) and
-- holds no sale of it, the add-on keeps that as the guild's days read: a stretch of no sale up to that answer's time
-- (newest id 0, saved like any stretch), its last full scan. The guild is whole while the game holds no sale of it,
-- across UI loads and restarts, for 28 days from that time; it is joined to the present (Joined: what is asked
-- again is only what is newer, its newest) once the game has answered so again in this UI load. James, 2026-12-12,
-- of Sons Of Mer: "that guild has no trader history and should be considered fully scanned like the rest", and "Its
-- fine to re-ask but should only be scanning to the last verified full scan time. Even for an empty guild we should
-- know the last time we determined empty: full scan success." The game's word that it has no more of a guild (its
-- request complete) makes nothing whole: a store the game let go of in part reads complete too (the shortguild
-- report); an answer leaves a store that had sales holding some, so only none held after it counts. A sale of it
-- held ends it: the guild's days are then the stretches of its sales, as any guild's.
--   HistoryHeld.Floor(guildId, time) -> true where kept: the game was asked for every sale of the guild older
--                                 than the oldest it holds, down to `time`, and has none (James, 2026-12-13: "If we
--                                 made a robust scan for a certain range, that range should be considered
--                                 scanned"): the newest stretch reads down to `time`, so a guild younger than 28
--                                 days is whole
--   HistoryHeld.Covers(guildId, from, to)   whether the days read hold every sale of the guild from `from` to `to`
--                                 (seconds): one stretch held spans both, the newest counted up to now where it
--                                 reaches the present and every sale the game has sent of the guild is read. So no
--                                 sale of the guild in that time is one not read
--   HistoryHeld.WHOLE             "history whole" (guildId, whole): a guild's days read came whole, or are whole no
--                                 more: told as Grow or Keep change them, and as the game's history of the guild
--                                 changes (GuildHistory.CHANGED: an answer, a sale, a reset): what shows a guild's
--                                 mark (the Scans' star) words it again
--   HistoryHeld.Forgot()          every sale was let go now ("Forget all sales"): Covers claims no time before it
--   HistoryHeld.Keep(mine)        only the guilds mine(guildId) says are his keep their days read (a guild he is in
--                                 no more: its days read go)
--
-- Saved in the world, the days read: historyHeld[guild id] = { newest id, newest time, oldest id, oldest time, ... }:
-- the stretches of the guild's sales the add-on has read with no sale missing, newest first, none overlapping, at
-- most STRETCHES_MOST, none wholly older than 28 days. An oldest id of 0 (Floor's) says that nothing older is missing
-- down to that time. A stretch is the game's: the stretch it holds up to date
-- (GuildHistory.Gapless), or a range it holds without a hole that meets a stretch held; each taken only once every
-- event the game holds of the guild has been read (History.Pending). historyForgot: the second "Forget all sales"
-- began (absent where it was never pressed); Covers claims no time before it.
local heldOf = {}
local world = nil
local STRETCHES_MOST = 40
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Saved = GM.Saved
local GuildHistory = GM.GuildHistory
local History = GM.History

local HistoryHeld = {}

HistoryHeld.WHOLE = "history whole"
Signal.Declare(HistoryHeld.WHOLE)

local KEPT_S = 28 * 86400
-- What WHOLE last told of each guild (told[id], false where nothing was told).
local told = {}
local answeredNone = {}          -- by guild: the game answered an ask of it holding no sale of it, this UI load
local guilds = {}               -- scratch: the guild list

Saved.Part("history held", function(w)
  local held = w.historyHeld
  if held ~= nil and type(held) ~= "table" or w.historyForgot ~= nil and type(w.historyForgot) ~= "number" then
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
  heldOf, world = w.historyHeld, w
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

local function Mine(guildId)
  for k = 1, GuildHistory.Guilds(guilds) do
    if guilds[k] == guildId then
      return true
    end
  end
  return false
end

-- Whether the newest stretch held reaches the present, by the game's word now (the file's top comment).
local function Present(guildId)
  local s = heldOf[guildId]
  if not s or not s[1] or not Mine(guildId) then
    return false
  end
  local _, gaplessId = GuildHistory.Gapless(guildId)
  return gaplessId ~= nil and gaplessId <= s[1] and GuildHistory.UpToDate(guildId)
end

-- What the game holds of the guild, taken into the days read once all of it has been read: the stretch it holds up
-- to date, and each range it holds without a hole that meets a stretch held.
local function Grow(guildId)
  if History.Pending(guildId) or GuildHistory.Count(guildId) == 0 then
    return
  end
  local gaplessTime, gaplessId = GuildHistory.Gapless(guildId)
  if gaplessId then
    Hold(guildId, GuildHistory.Id(guildId, 1), GuildHistory.Time(guildId, 1), gaplessId, gaplessTime)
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
  local floor, sum, present = now - KEPT_S, 0, Present(guildId)
  for at = 1, #s, 4 do
    local top, low = at == 1 and present and now or s[at + 1], s[at + 3]
    if low < floor then
      low = floor
    end
    if top > low then
      sum = sum + top - low
    end
  end
  return math.min(KEPT_S, sum) / 86400
end

-- None: its newest stretch held is the game's answer that it held no sale of the guild, less than 28 days ago, and
-- the game holds none of it now (the file's top comment).
local function None(guildId)
  local s = heldOf[guildId]
  return s ~= nil and s[1] == 0 and s[2] >= Clock.Seconds() - KEPT_S and GuildHistory.Count(guildId) == 0
    and Mine(guildId)
end

-- Joined: the newest stretch held reaches the present, and the next stretch, where one is held, is older than the
-- days kept (no gap among the days that count).
local function Joined(guildId)
  local s = heldOf[guildId]
  return Present(guildId) and (s[5] == nil or s[6] < Clock.Seconds() - KEPT_S)
    or answeredNone[guildId] == true and None(guildId)
end

-- Whole: the newest stretch held reaches the present and goes back 28 days; or the guild has no sale (None).
local function Whole(guildId)
  local s = heldOf[guildId]
  return s ~= nil and s[1] ~= nil and s[4] <= Clock.Seconds() - KEPT_S and Present(guildId) or None(guildId)
end

-- Tells WHOLE where the guild's days read are whole, or whole no more, otherwise than it last told.
local function Tell(guildId)
  local is = Whole(guildId)
  if is ~= (told[guildId] or false) then
    told[guildId] = is
    Signal.Emit(HistoryHeld.WHOLE, guildId, is)
  end
end

local function Forget(guildId)
  heldOf[guildId] = nil
end

function HistoryHeld.Keep(mine)
  for guildId in pairs(heldOf) do
    if not mine(guildId) then
      Forget(guildId)
    end
  end
  for guildId in pairs(told) do
    Tell(guildId)
  end
end

-- A guild he is in no more holds no day read (it is let go at the next Keep). The newest stretch counts up to now
-- only where every sale the game holds of the guild has been read (none woken unread, History.Pending, and its newest
-- held): a sale the game has pushed and the reading job has not read yet lies in no stretch held, so the stretch
-- reaches no later than its newest sale read.
function HistoryHeld.Covers(guildId, from, to)
  local s = heldOf[guildId]
  if not s or not s[1] or not Mine(guildId)
      or world and world.historyForgot and from <= world.historyForgot then
    return false
  end
  local count = GuildHistory.Count(guildId)
  local present = Present(guildId) and not History.Pending(guildId)
    and (count == 0 or GuildHistory.Id(guildId, 1) <= s[1])
  for at = 1, #s, 4 do
    local top = at == 1 and present and Clock.Seconds() or s[at + 1]
    if s[at + 3] <= from and to <= top then
      return true
    end
  end
  return false
end

-- "Forget all sales" let every sale go (the wiring tells it as it begins): the days read stay, so that what was
-- forgotten is not read again from the game (as the forget keeps each guild's coverage), but they no longer claim
-- the sales of any time before it (Covers). Saved: historyForgot, the second it began.
function HistoryHeld.Forgot()
  world.historyForgot = Clock.Seconds()
end

-- Runs take(...) and tells where it made the guild's days read whole, or whole no more.
local function Telling(take)
  return function(guildId, ...)
    take(guildId, ...)
    Tell(guildId)
  end
end

HistoryHeld.Grow, HistoryHeld.Days, HistoryHeld.Whole = Telling(Grow), Days, Whole
HistoryHeld.Joined = Joined

-- The game was asked for every sale of the guild from the oldest it holds down to `time`, and what it holds now is
-- all there is (the history fill says so, after asking by those times): the newest stretch held reads down to
-- `time` with no sale missing,
-- kept as an oldest id of 0 at that time, which every later stretch joined to it keeps (Hold: the smaller id). Only
-- where what the game holds is one stretch from the present down, all of it read; false else, and nothing is kept.
function HistoryHeld.Floor(guildId, time)
  Grow(guildId)
  local s, count = heldOf[guildId], GuildHistory.Count(guildId)
  local _, gaplessId = GuildHistory.Gapless(guildId)
  local can = s ~= nil and s[1] ~= nil and count > 0 and not History.Pending(guildId) and gaplessId ~= nil
    and gaplessId <= GuildHistory.Id(guildId, count) and s[3] <= gaplessId and Present(guildId)
  if can and s[4] > time then
    Hold(guildId, s[1], s[2], 0, time)
  end
  Tell(guildId)
  return can
end

-- The game's history of a guild changed: an answer that leaves it holding no sale of the guild is kept as its days
-- read (a stretch of none up to now, in place of any before: the game has none of them), and joins it to the present
-- for this UI load; a sale held, or the game letting go of what it held (reset), takes the join off. Then its mark
-- is told again where it changed.
local function Heard(guildId, answered, _, reset)
  if reset or GuildHistory.Count(guildId) > 0 then
    answeredNone[guildId] = nil
  elseif answered and Mine(guildId) then
    answeredNone[guildId] = true
    heldOf[guildId] = { 0, Clock.Seconds(), 0, 0 }
  end
  Tell(guildId)
end

-- The reading job has read a guild: what it read joins the days read where it meets them. The game's history of a
-- guild changed (an answer, a sale, a reset): its mark is told again where it changed.
Signal.On(History.READ, HistoryHeld.Grow)
Signal.On(GuildHistory.CHANGED, Heard)

GM.HistoryHeld = HistoryHeld
