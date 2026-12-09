-- History: each of the player's guilds' trader sales read from the game's history into Sales, newest first, in
-- small steps of a background job, each sale once. The player's purchases go to the journal and never to Sales;
-- his own sales go to Sales flagged as his, and to the journal.
--
--   History.READ   "history read" (guildId, events, kept): a guild has nothing left unread; how many events this
--                  pass read and how many sales it kept. Not told for a pass that read nothing
--   History.Wake(guildId)   the guild's history may hold something unread: read it once the arrival has settled
--   History.Reading()       the reading job is under way
--   History.SLICE_MS 3, History.SLICE_EVENTS 100, History.SLICE_EVERY_MS 100: a step reads for at most 3 ms and
--                  100 events, at most one step every 100 ms
--   History.FETCH_EVERY_S 3 hours: how seldom the game is asked for more history (kept across loads)
--
-- What is read: for a guild, the newest stretch of ids the game holds (GuildHistory.Ranges, in any order) that
-- Sales' coverage of the guild lacks; from the newest event of it down, until the stretch ends or the step's
-- share is spent. The step adds the sales it read, notes the ids it read with Sales.Cover and ends with
-- Saved.Flush, so a tree saved between two steps holds whole steps: a reload, a stretch the game fills later or
-- the same events offered again read nothing twice. A sale is kept where its quantity and price are above 0, it
-- is not redacted, and it is 28 days old at most (what Sales keeps); the item is Items.Resolve's of the link, with
-- no question asked of the game. The player is the account the game names, compared without case.
--
-- When: nothing before "settled" (the first seconds after arrival belong to every add-on); then every guild once,
-- and each guild again when the game says its history changed. A step that Room refuses (Room.For(ROOM_MB)) ends the
-- job, and reading is tried again RETRY_MS later.
--
-- Fetching: at "settled", where FETCH_EVERY_S has passed since the last fetch, the flow "history fetch" asks the game
-- for each guild's last 28 days, one guild and one ask at a time, the way the History screen's "Show More" asks:
-- an ask answered is followed by the next after ASK_GAP_MS; a guild is left when its window is complete, after
-- FETCH_ASKS asks, after IDLE_MOST answers of nothing to wait for, or when no answer came in FETCH_WAIT_MS.
--
-- What is saved in the world: historyFetched, when the last fetch began (seconds since 1970).
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Work = GM.Work
local Room = GM.Room
local Flow = GM.Flow
local Loop = GM.Loop
local Events = GM.Events
local GuildHistory = GM.GuildHistory
local Saved = GM.Saved
local Items = GM.Items
local Sales = GM.Sales
local Journal = GM.Journal
local Trades = GM.Trades

local History = {}

History.READ = "history read"
History.SLICE_MS, History.SLICE_EVENTS, History.SLICE_EVERY_MS = 3, 100, 100
History.FETCH_EVERY_S = 3 * 3600
Signal.Declare(History.READ)

local SLICE_MS, SLICE_EVENTS, SLICE_EVERY_MS = History.SLICE_MS, History.SLICE_EVENTS, History.SLICE_EVERY_MS
local KEPT_S = 28 * 86400
local ROOM_MB = 5            -- Room's limit less this is the pool at which reading waits: 80 MB
local RETRY_MS = 30000
local FETCH_ASKS, IDLE_MOST, ASK_GAP_MS, IDLE_GAP_MS, FETCH_WAIT_MS = 400, 5, 500, 1000, 90000

local lower = string.lower

local world = nil
local settled = false
local queue, queued, count = {}, {}, 0   -- the guilds to read, in order, each once
local job = nil
local nextSliceAt = 0
local passSeen, passKept = {}, {}       -- guild id -> this pass's figures
local me, meLower = "", ""
local held, covered, guilds = {}, {}, {}  -- scratch: the game's ranges, Sales' coverage, the guild list

Saved.Part("history fetch", function(w)
  return w.historyFetched == nil or type(w.historyFetched) == "number"
end, function(w)
  world = w
end)

local function IsMe(name)
  return name == me or (#name == #me and lower(name) == meLower)
end

-- The newest stretch of ids the game holds that coverage lacks: its highest and lowest id, or nothing.
local function Stretch(guildId)
  local ranges = GuildHistory.Ranges(guildId, held)
  local m = Sales.Ranges(guildId, covered) * 2
  local top, bottom = nil, nil
  for k = 1, ranges do
    local newest, oldest = held[2 * k - 1], held[2 * k]
    local x, low, at = newest, oldest, m
    while at >= 2 and covered[at - 1] > x do   -- coverage above x is no matter
      at = at - 2
    end
    while at >= 2 and covered[at - 1] <= x and x <= covered[at] do
      x, at = covered[at - 1] - 1, at - 2
    end
    if at >= 2 and covered[at] + 1 > low then
      low = covered[at] + 1
    end
    if x >= oldest and (not top or x > top) then
      top, bottom = x, low
    end
  end
  return top, bottom
end

-- The first index whose event id is at or below `id` (ids fall as the index rises); count + 1 where none is.
local function FirstAtOrBelow(guildId, count, id)
  local lo, hi = 1, count + 1
  while lo < hi do
    local mid = math.floor((lo + hi) / 2)
    if GuildHistory.Id(guildId, mid) <= id then
      hi = mid
    else
      lo = mid + 1
    end
  end
  return lo
end

-- One event: into Sales, the journal, both or neither. Returns true where a sale was kept.
local function Take(guildId, eventId, time, seller, buyer, link, quantity, price, redacted, now)
  if redacted or not (quantity and quantity > 0 and price and price > 0 and link) then
    return false
  end
  local mine, sold = IsMe(buyer or ""), IsMe(seller or "")
  if (mine or sold) and time >= now - Journal.DAYS * 86400 or time >= now - KEPT_S then
    local item, kind = Items.Resolve(link)
    if not item then
      return false
    end
    if mine then
      Trades.FromHistory(Journal.BOUGHT, guildId, eventId, item, kind, quantity, price, time)
      return false
    end
    if sold then
      Trades.FromHistory(Journal.SOLD, guildId, eventId, item, kind, quantity, price, time)
    end
    return time >= now - KEPT_S and Sales.Add(item, kind, guildId, quantity, price, time, sold)
  end
  return false
end

-- Reads one slice of a guild's unread history. Returns true when nothing is left unread.
local function Slice(guildId, deadline)
  local events = GuildHistory.Count(guildId)
  local top, bottom = Stretch(guildId)
  if events == 0 or not top or not Sales.Guild(guildId) then
    return true
  end
  local now = Clock.Seconds()
  local index = FirstAtOrBelow(guildId, events, top)
  local seen, kept, last, whole = 0, 0, nil, false
  while true do
    if index > events then
      whole = true
      break
    end
    local id, time, seller, buyer, link, quantity, price, redacted = GuildHistory.Event(guildId, index)
    if id < bottom then
      whole = true
      break
    end
    if Take(guildId, id, time, seller, buyer, link, quantity, price, redacted, now) then
      kept = kept + 1
    end
    last, seen, index = id, seen + 1, index + 1
    if seen >= SLICE_EVENTS or Clock.Ms() >= deadline then
      break
    end
  end
  Sales.Cover(guildId, whole and bottom or last, top)
  Saved.Flush()
  passSeen[guildId], passKept[guildId] = (passSeen[guildId] or 0) + seen, (passKept[guildId] or 0) + kept
  return false
end

local function Finished(guildId)
  queued[guildId] = nil
  local seen, kept = passSeen[guildId] or 0, passKept[guildId] or 0
  passSeen[guildId], passKept[guildId] = nil, nil
  if seen > 0 then
    Signal.Emit(History.READ, guildId, seen, kept)
  end
end

local Start

local function Step(_, deadline)
  local now = Clock.Ms()
  if now < nextSliceAt then
    return false
  end
  if not Room.For(ROOM_MB) then
    Events.Later("history again", RETRY_MS, Start)
    return true
  end
  nextSliceAt = now + SLICE_EVERY_MS
  local guildId = queue[1]
  if not guildId then
    return true
  end
  if now + SLICE_MS < deadline then
    deadline = now + SLICE_MS
  end
  if Slice(guildId, deadline) then
    table.remove(queue, 1)
    count = count - 1
    Finished(guildId)
  end
  return count == 0
end

Start = function()
  if job or not settled or count == 0 or not Saved.World() then
    return
  end
  job = Work.Add({ name = "history", label = "Reading guild sales", rank = Work.BACKGROUND, step = Step, done = function()
    job = nil
  end })
end

function History.Wake(guildId)
  if not queued[guildId] then
    queued[guildId] = true
    count = count + 1
    queue[count] = guildId
  end
  Start()
end

function History.Reading()
  return job ~= nil
end

-- Fetching, a flow: the guilds' ids and the one ask under way are its context.
Flow.Step("history: next guild", function(flow, c)
  if c.handle then
    Flow.Give(flow, c.handle)
    c.handle = nil
  end
  c.at = c.at + 1
  local guildId = c.guilds[c.at]
  if not guildId then
    return Flow.End("done")
  end
  local now = Clock.Seconds()
  c.request = GuildHistory.Ask(guildId, now, now - KEPT_S)
  if not c.request then
    return Flow.To("history: next guild")
  end
  c.handle, c.asks, c.idle = Flow.Took(flow, GuildHistory.Drop, c.request), 0, 0
  return Flow.NEXT
end)

Flow.Step("history: ask", function(_, c)
  if GuildHistory.Complete(c.request) or c.asks >= FETCH_ASKS then
    return Flow.To("history: next guild")
  end
  c.asks = c.asks + 1
  local state = GuildHistory.More(c.request)
  if state == GuildHistory.REFUSED then
    return Flow.To("history: next guild")
  end
  if state == GuildHistory.READY then
    c.idle = c.idle + 1
    return c.idle >= IDLE_MOST and Flow.To("history: next guild") or Flow.Wait(IDLE_GAP_MS)
  end
  return Flow.NEXT
end)

Flow.Step("history: answer", function(_, c, signal, guildId)
  if signal == Flow.TIMEOUT then
    return Flow.To("history: next guild")
  end
  if signal == GuildHistory.CHANGED and guildId == c.guilds[c.at] then
    c.idle = 0
    return Flow.To("history: pause")
  end
  return Flow.Wait(FETCH_WAIT_MS, GuildHistory.CHANGED)
end)

Flow.Step("history: pause", function(_, _, signal)
  if signal == Flow.TIMEOUT then
    return Flow.To("history: ask")
  end
  return Flow.Wait(ASK_GAP_MS)
end)

Flow.Define("history fetch", { "history: next guild", "history: ask", "history: answer", "history: pause" })

local function Fetch(now)
  if (world.historyFetched or 0) + History.FETCH_EVERY_S > now then
    return
  end
  local list = {}
  GuildHistory.Guilds(list)
  if list[1] and Flow.Start("history fetch", { guilds = list, at = 0 }) then
    world.historyFetched = now
  end
end

Signal.On(Loop.LOADED, function()
  me = GuildHistory.Me() or ""
  meLower = lower(me)
end)

Signal.On(Loop.SETTLED, function()
  settled = true
  if not Saved.World() then
    return
  end
  for k = 1, GuildHistory.Guilds(guilds) do
    History.Wake(guilds[k])
  end
  Fetch(Clock.Seconds())
end)

Signal.On(GuildHistory.CHANGED, History.Wake)

GM.History = History
