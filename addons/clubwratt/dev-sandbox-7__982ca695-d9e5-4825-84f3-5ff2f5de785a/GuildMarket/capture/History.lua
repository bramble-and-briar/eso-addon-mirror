-- History: each of the player's guilds' trader sales read from the game's history into Sales, newest first, in
-- small steps of a background job, each sale once. The player's purchases go to the journal and never to Sales; his
-- own sales go to Sales flagged as his, and to the journal. What is read is what the game holds and tells by itself:
-- nothing here asks it for more.
--
--   History.READ   "history read" (guildId, events, kept, own, bought): a guild has nothing left unread; how many
--                  events this pass read, how many sales it kept, how many of those were his own sales, and how many
--                  events were his purchases. Not told for a pass that read nothing
--   History.DONE   "history all read" (): the reading job has ended, nothing left unread but what waits for room
--   History.Wake(guildId)   the guild's history may hold something unread: read it once the arrival has settled
--   History.Reading()       the reading job is under way
--   History.Pending(guildId)   the guild's history may hold something unread (woken, not yet read): while it is
--                  not, every event the game holds of the guild has been read
--   History.Say(fn)         fn() -> the bar's words while the job runs (HistoryReader's status); "Reading guild sales"
--                  where it says nothing
--   History.SLICE_MS 3, History.SLICE_EVENTS 100, History.SLICE_EVERY_MS 100: a step reads for at most 3 ms and
--                  100 events, at most one step every 100 ms
--
-- What is read: for a guild, the newest stretch of ids the game holds (GuildHistory.Ranges, in any order) that
-- Sales' coverage of the guild lacks; from the newest event of it down, until the stretch ends or the step's
-- share is spent. The step adds the sales it read, notes the ids it read with Sales.Cover and ends with
-- Saved.Flush, so a tree saved between two steps holds whole steps: a reload, a stretch the game fills later or
-- the same events offered again read nothing twice. A sale is kept where its quantity and price are above 0, it
-- is not redacted, and it is 28 days old at most (what Sales keeps); the item is Items.Resolve's of the link, with
-- no question asked of the game, but for his own trades: their item is Trades.Item's, named by the game where no
-- item of the link has a name. The player is the account the game names (Text.SameAccount).
--
-- When: nothing before "settled" (the first seconds after arrival belong to every add-on); then every guild once,
-- and each guild again when the game says its history changed. With little room the job rests where it stands, as
-- every background job does (Work's REST), and goes on as the room opens. While the job runs the bar says History.Say's words, its fraction
-- the guilds read of those waiting, never falling back.
--
-- His own trades, once (world.historyOwn): a build that knew the player only by his name with its "@" read his
-- trades as other people's. Where the mark is not set, at "settled" every event the game holds is walked once
-- more for his purchases and sales alone, which Trades.FromHistory keeps once each. Then the mark is set.
--
-- What is saved in the world: historyOwn, the mark.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Work = GM.Work
local Room = GM.Room
local Loop = GM.Loop
local Events = GM.Events
local GuildHistory = GM.GuildHistory
local Saved = GM.Saved
local Items = GM.Items
local Sales = GM.Sales
local Journal = GM.Journal
local Trades = GM.Trades

local History = {}

History.READ, History.DONE = "history read", "history all read"
History.SLICE_MS, History.SLICE_EVENTS, History.SLICE_EVERY_MS = 3, 100, 100
Signal.Declare(History.READ)
Signal.Declare(History.DONE)

local SLICE_MS, SLICE_EVENTS, SLICE_EVERY_MS = History.SLICE_MS, History.SLICE_EVENTS, History.SLICE_EVERY_MS
local DAYS = 28
local KEPT_S = DAYS * 86400
local READING = "Reading guild sales"   -- the bar's word where History.Say's say nothing


local world = nil
local settled = false
local queue, queued, count = {}, {}, 0   -- the guilds to read, in order, each once
local job = nil
local nextSliceAt = 0
local passSeen, passKept, passOwn, passBought = {}, {}, {}, {}   -- guild id -> this pass's figures
local me = ""                           -- the player's account, as the game gives it
local held, covered, guilds = {}, {}, {}  -- scratch: the game's ranges, Sales' coverage, the guild list
local readGuilds = 0                    -- guilds read since the job began, for the bar's fraction

Saved.Part("history", function(w)
  return (w.historyFetched == nil or type(w.historyFetched) == "number")
    and (w.historyOwn == nil or type(w.historyOwn) == "number")
end, function(w)
  world = w
  w.historyFetched = nil       -- when the three-hourly fetch last began: the reader that replaced it keeps no clock
end)

-- The bar's word while the reading job runs: History.Say's, the fraction the guilds read of those waiting.
local shown = { label = "", rank = Work.BACKGROUND, progress = nil }
local Say = function() return nil end

-- Whether an account the history names is the player: Text.SameAccount, the add-on's one compare of accounts
-- (without the "@" and without case, since the history and the game's own name for him do not always agree on
-- either).
local function IsMe(name)
  return Text.SameAccount(name, me)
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

-- One event: into Sales, the journal, both or neither. Returns true where a sale was kept, and whether it was his
-- purchase and whether his sale.
local function Take(guildId, eventId, time, seller, buyer, link, quantity, price, redacted, now)
  if redacted or not (quantity and quantity > 0 and price and price > 0 and link) then
    return false, false, false
  end
  local mine, sold = IsMe(buyer or ""), IsMe(seller or "")
  if (mine or sold) and time >= now - Journal.DAYS * 86400 or time >= now - KEPT_S then
    local item, kind
    if mine or sold then
      item, kind = Trades.Item(link)
    else
      item, kind = Items.Resolve(link)
    end
    if not item then
      return false, mine, sold
    end
    if mine then
      Trades.FromHistory(Journal.BOUGHT, guildId, eventId, item, kind, quantity, price, time)
      return false, true, false
    end
    if sold then
      Trades.FromHistory(Journal.SOLD, guildId, eventId, item, kind, quantity, price, time)
    end
    return time >= now - KEPT_S and Sales.Add(item, kind, guildId, quantity, price, time, sold), false, sold
  end
  return false, mine, sold
end

-- The slice under way: the guild, the highest and the last id of the events it has taken in, and the event in hand. One that
-- threw left them kept and not noted as read: they are noted before anything more is read, or they would be read and added again.
-- An event that threw twice running is passed over: it would throw at every pass, and its guild and those after it wait for good.
local slice = { guildId = nil, top = 0, last = nil, at = nil }
local threwAt = nil                     -- the event in hand as the last slice threw

local function Note()
  local guildId, last, at = slice.guildId, slice.last, slice.at
  slice.guildId, slice.last, slice.at = nil, nil, nil
  if guildId and at and at == threwAt then
    last = at
    Log.Once("history event " .. tostring(at), "capture C04", "history: event %.0f of guild %s threw twice and is passed over", at, guildId)
  end
  threwAt = guildId and at or threwAt
  if guildId and last then
    Sales.Cover(guildId, last, slice.top)
    Saved.Flush()
  end
end

-- Reads one slice of a guild's unread history. Returns true when nothing is left unread.
local function Slice(guildId, deadline)
  Note()
  local events = GuildHistory.Count(guildId)
  local top, bottom = Stretch(guildId)
  if events == 0 or not top or not Sales.Guild(guildId) then
    return true
  end
  local now = Clock.Seconds()
  local index = FirstAtOrBelow(guildId, events, top)
  local seen, kept, last, whole, bought, own = 0, 0, nil, false, 0, 0
  slice.guildId, slice.top = guildId, top
  while true do
    if index > events then
      whole = true
      break
    end
    slice.at = GuildHistory.Id(guildId, index)
    local id, time, seller, buyer, link, quantity, price, redacted = GuildHistory.Event(guildId, index)
    if id < bottom then
      whole = true
      break
    end
    local took, mine, sold = Take(guildId, id, time, seller, buyer, link, quantity, price, redacted, now)
    if took then
      kept = kept + 1
    end
    bought, own = bought + (mine and 1 or 0), own + (sold and took and 1 or 0)
    last, seen, index = id, seen + 1, index + 1
    slice.last = id
    if seen >= SLICE_EVENTS or Clock.Ms() >= deadline then
      break
    end
  end
  slice.at = nil
  Sales.Cover(guildId, whole and bottom or last, top)
  slice.guildId, slice.last = nil, nil
  Saved.Flush()
  passSeen[guildId], passKept[guildId] = (passSeen[guildId] or 0) + seen, (passKept[guildId] or 0) + kept
  passOwn[guildId], passBought[guildId] = (passOwn[guildId] or 0) + own, (passBought[guildId] or 0) + bought
  return false
end

local function Finished(guildId)
  queued[guildId] = nil
  local seen, kept, own, bought = passSeen[guildId] or 0, passKept[guildId] or 0, passOwn[guildId] or 0,
    passBought[guildId] or 0
  passSeen[guildId], passKept[guildId], passOwn[guildId], passBought[guildId] = nil, nil, nil, nil
  readGuilds = readGuilds + 1
  shown.progress = math.max(shown.progress or 0, readGuilds / (readGuilds + count))  -- (a guild woken meanwhile
                                                                                     -- holds it; it never falls back)
  if seen > 0 then
    Signal.Emit(History.READ, guildId, seen, kept, own, bought)
  end
end

local Start

local function Step(_, deadline)
  local now = Clock.Ms()
  if now < nextSliceAt then
    return false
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
  shown.label = Say() or READING          -- (after the slice: what it read may have made a guild's days whole)
  return count == 0
end

Start = function()
  if job or not settled or count == 0 or not Saved.World() then
    return
  end
  job = Work.Add({ name = "history", rank = Work.BACKGROUND, step = Step, done = function(_, reason)
    job = nil
    if reason == "failed" then
      Note()
    end
    Work.Hide(shown)
    Signal.Emit(History.DONE)
  end })
  readGuilds, shown.progress, shown.label = 0, 0, Say() or READING
  Work.Show(shown)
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

function History.Pending(guildId)
  return queued[guildId] == true
end

function History.Say(fn)
  Say = fn
end

-- The walk for his own trades alone (the file's top comment): a job, SLICE_EVENTS events a step at most.
local OWN_MARK = 1
local own = nil                -- the walk under way: { guilds, at, index }

local function OwnStep(_, deadline)
  local now = Clock.Seconds()
  for _ = 1, SLICE_EVENTS do
    local guildId = own.guilds[own.at]
    if not guildId then
      world.historyOwn = OWN_MARK
      Saved.Flush()
      own = nil
      return true
    end
    if own.index > GuildHistory.Count(guildId) then
      own.at, own.index = own.at + 1, 1
    else
      local id, time, seller, buyer, link, quantity, price, redacted = GuildHistory.Event(guildId, own.index)
      own.index = own.index + 1
      local mine, sold = IsMe(buyer or ""), IsMe(seller or "")
      if (mine or sold) and not redacted and link and (quantity or 0) > 0 and (price or 0) > 0
          and time >= now - Journal.DAYS * 86400 then
        local item, kind = Trades.Item(link)
        if item then
          Trades.FromHistory(mine and Journal.BOUGHT or Journal.SOLD, guildId, id, item, kind, quantity, price, time)
        end
      end
    end
    if Clock.Ms() >= deadline then
      break
    end
  end
  Saved.Flush()
  return false
end

Signal.On(Loop.LOADED, function()
  me = GuildHistory.Me() or ""
end)

Loop.Settled("history", function()
  settled = true
  if not Saved.World() then
    return
  end
  for k = 1, GuildHistory.Guilds(guilds) do
    History.Wake(guilds[k])
  end
  if world.historyOwn ~= OWN_MARK and not own then
    own = { guilds = {}, at = 1, index = 1 }
    if GuildHistory.Guilds(own.guilds) > 0 then
      Work.Add({ name = "history: his own trades", rank = Work.BACKGROUND, step = OwnStep })
    else
      world.historyOwn, own = OWN_MARK, nil       -- (in no guild: there is nothing to walk)
    end
  end
end)

-- A guild's history changed: read it.
Signal.On(GuildHistory.CHANGED, function(guildId)
  History.Wake(guildId)
end)

GM.History = History
