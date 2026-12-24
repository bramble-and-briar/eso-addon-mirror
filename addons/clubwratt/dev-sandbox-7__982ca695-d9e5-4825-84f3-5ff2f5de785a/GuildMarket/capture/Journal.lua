-- Trades: the player's own trades and listings into the journal (facts/Journal), each once. A purchase is booked
-- live at the trader (capture/Purchases' "purchase booked") and, where the trader is of one of his guilds, read
-- again later from that guild's history with him as the buyer: the two are one trade. An own sale comes from the
-- history alone. A listing of his is written as he posts it (capture/Own's "own listing posted", booked live at
-- that minute: its own record unless the list's sighting of this very posting, within MATCH_S of now, wrote it
-- already; an earlier alike listing's record is another listing's, whatever became of it) and from each list of his listings facts/Own keeps ("own listings read"; "read ended", since a read
-- of a trader gives facts/Own the listings of his it shows; and once at "settled" for the lists kept before, as a
-- background job, a few listings a frame: in one frame the walk took 301 ms, console.log 61867): a listing a list holds is the record of that guild, item, units and price put up within
-- LIST_MATCH_S of its end less Listed.RUN_S (the end is kept to the hour), one record a listing. A listing he takes
-- down at the trader (capture/Own's "own listing cancelled") has its record marked taken down at that minute (the
-- record of that guild, item, units and price put up within LIST_MATCH_S of its end less the run, not marked yet;
-- written so marked where none is). Whether a listing sold or ran out is never written, nor a cancel the add-on did
-- not see: the Trades page derives them.
--
--   Trades.KEPT    "trade kept" (sort, guildId, item, kind, units, price, time, eventId, anew): a trade was written
--                  (anew true), or took its event id or its booking (false); whoever knows its Fair Price sets it
--                  with SetFair
--   Trades.FromHistory(sort, guildId, eventId, item, kind, units, price, time) -> "written", "again", "matched"
--                  or "refused"
--                  a purchase (Journal.BOUGHT) or an own sale (Journal.SOLD) the history holds. "again": a trade of
--                  that guild and sort holds the event id. "matched": a purchase booked live with no event id yet,
--                  of that guild, item, units and price within MATCH_S of the event, took the id (the nearest in
--                  time); so did an own sale booked from its mail with no event id yet, which is then no longer
--                  booked live (Pending no more on Trades). "written": a new trade. A trade older than Journal.DAYS is refused. The caller ends
--                  its step with Saved.Flush
--   Trades.Booked(trader, item, kind, stack, price, time)
--                  the listener of "purchase booked": a trade of that guild read from the history, not yet booked,
--                  of the item, units and price within MATCH_S, is this purchase and is marked booked; else a new
--                  trade with no event id. Ends with Saved.Flush
--   Trades.SetFair(sort, guildId, item, units, price, time, eventId, fair [, kind]) -> true or false
--                  sets the Fair Price for one of the trade KEPT named: of two alike in one minute, of one of that kind
--                  before any of another, and of one that has none yet
--   Trades.Item(link) -> item, kind, named
--                  the item of a trade of his, for capture: Items.Resolve's of the link, with the name and quality
--                  the game gives for it (ItemInfo.Named) where no item of the link has a name yet, since a guild's
--                  history gives a link and no name. An item met nameless is placed as if new and folds into the
--                  named one (Items.Resolve), so a piece of gear joins the item of its name that scans fill.
--                  `named`: the game's name was taken. Nothing where Resolve keeps nothing
--   Trades.FromMail(guildId, item, kind, units, price, time, k) -> "written", "again" or "refused"
--                  an own sale its mail tells of (capture/SaleMail): the k-th sale of that guild, item, units and
--                  price within MATCH_S of `time`. "again": k such sales are kept there already (the history's, or
--                  this mail's read before). "written": a sale with no event id, booked live: Trades shows it
--                  Pending until the history's sale takes it (FromHistory)
--   Trades.MATCH_S 600: a booking and its history event lie within ten minutes of each other
--   Trades.LIST_MATCH_S 7200: a listing's record and its sighting on a list lie within two hours of each other
--   Trades.Remember(guildId) -> written   the listings facts/Own holds for the guild, each given its record
--
-- Items are compared through Items.Into, so a purchase booked under an item since folded is still that item.
--
-- Trades kept with a nameless item (builds to 0.1.11 asked the game no name): at each "settled", a background job
-- walks the journal once and names each such item through Trades.Item. It then folds each purchase kept twice: a
-- purchase read from the history with no live booking, and a live booking with no event id, that Twin's key now
-- finds the same (two items since folded into one).
-- Where every item has a name it asks the game nothing.
-- Subscribes to "purchase booked" as the add-on loads (capture/Purchases, GM.Purchases, loads after this file and
-- declares it; where the add-on has no GM.Purchases nothing is subscribed); sets the journal's retention then.
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Work = GM.Work
local Loop = GM.Loop
local ItemInfo = GM.ItemInfo
local Saved = GM.Saved
local Items = GM.Items
local Traders = GM.Traders
local Journal = GM.Journal
local Own = GM.Own

local Trades = {}

Trades.KEPT = "trade kept"
Trades.MATCH_S = 600
Trades.LIST_MATCH_S = 7200
Signal.Declare(Trades.KEPT)

local MATCH_S, LIST_MATCH_S = Trades.MATCH_S, Trades.LIST_MATCH_S
local BOUGHT, SOLD, LISTED = Journal.BOUGHT, Journal.SOLD, Journal.LISTED
local floor, abs = math.floor, math.abs

-- The records of the window [time - window, time + window] that `test` takes: the nearest in time (its day and
-- place) and how many. With a `kind`, one of that kind before any of another: two pieces of one gear name, alike in units and
-- price, are two trades, and only where none of the kind is there may the link have been told otherwise.
local OTHER_KIND = 1e9

local function Seek(time, test, a, b, c, d, e, window, kind)
  window = window or MATCH_S
  local bestDay, bestAt, bestGap, n = nil, nil, nil, 0
  for day = Saved.Days(time - window), Saved.Days(time + window) do
    for i = 1, Journal.Open(day) do
      local gap = test(i, time, a, b, c, d, e)
      if gap then
        n = n + 1
        if kind then
          local _, _, its, itsKind = Journal.Read(i)
          gap = (its == b and itsKind == kind) and gap or gap + OTHER_KIND     -- (`b`: the item, in every test that is handed a kind)
        end
        if not bestGap or gap < bestGap then
          bestDay, bestAt, bestGap = day, i, gap
        end
      end
    end
  end
  return bestDay, bestAt, n
end

local function Gap(rowTime, time)
  local gap = abs(rowTime - time)
  return gap <= MATCH_S and gap or nil
end

-- A trade of this sort and guild holding the event id.
local function HoldsEvent(i, time, sort, guildId, eventId)
  local s, g, _, _, _, _, t, id = Journal.Read(i)
  return s == sort and g == guildId and id == eventId and Gap(t, time) or nil
end

-- A purchase of the same guild, item, units and price, with no event id (`booked` true) or not yet booked (false).
local function Twin(i, time, guildId, item, units, price, booked)
  local s, g, it, _, u, p, t, id, _, live = Journal.Read(i)
  if s ~= BOUGHT or g ~= guildId or u ~= units or p ~= price or Items.Into(it) ~= Items.Into(item) then
    return nil
  end
  if booked and (id ~= 0 or not live) or not booked and (id == 0 or live) then
    return nil
  end
  return Gap(t, time)
end

-- An own sale of the same guild, item, units and price: booked from its mail with no event id yet (`booked` true),
-- or any (false).
local function SaleTwin(i, time, guildId, item, units, price, booked)
  local s, g, it, _, u, p, t, id, _, live = Journal.Read(i)
  if s ~= SOLD or g ~= guildId or u ~= units or p ~= price or Items.Into(it) ~= Items.Into(item) then
    return nil
  end
  if booked and (id ~= 0 or not live) then
    return nil
  end
  return Gap(t, time)
end

-- A listing of his of the same guild, item, units and price put up within `within` (LIST_MATCH_S).
local function SameListing(i, put, guildId, item, units, price, within)
  local s, g, it, _, u, p, t = Journal.Read(i)
  if s ~= LISTED or g ~= guildId or u ~= units or p ~= price or Items.Into(it) ~= Items.Into(item) then
    return nil
  end
  local gap = abs(t - put)
  return gap <= (within or LIST_MATCH_S) and gap or nil
end

-- A listing of his of the same guild, item, units and price put up within `within`, not marked taken down.
local function OpenListing(i, put, guildId, item, units, price, within)
  local _, _, _, _, _, _, _, taken = Journal.Read(i)
  return taken == 0 and SameListing(i, put, guildId, item, units, price, within) or nil
end

local function Tell(i, anew)
  local sort, guildId, item, kind, units, price, time, eventId = Journal.Read(i)
  Signal.Emit(Trades.KEPT, sort, guildId, item, kind, units, price, time, eventId, anew)
end

-- Sets a found trade's event id and booking, keeps its Fair Price, and tells it.
local function Take(day, i, eventId, live)
  Journal.Open(day)
  local _, _, _, _, _, _, time, _, fair = Journal.Read(i)
  Journal.Set(i, eventId, fair, live)
  for j = 1, Journal.Open(day) do
    local _, _, _, _, _, _, t, id, _, l = Journal.Read(j)
    if t == time and id == eventId and l == live then
      return Tell(j, false)
    end
  end
end

local function Written(sort, guildId, item, kind, units, price, time, eventId, live)
  if not Journal.Add(sort, guildId, item, kind, units, price, time, eventId, 0, live) then
    return "refused"
  end
  -- (found again by all it says, the last of those alike: a day lists the records of one minute as they were written)
  local minute, written = time - time % 60, nil
  for j = 1, Journal.Open(Saved.Days(time)) do
    local s, g, it, k, u, p, t, id, _, l = Journal.Read(j)
    if t == minute and id == eventId and l == live and s == sort and g == guildId and it == item and k == kind and u == units
        and p == price then
      written = j
    end
  end
  if written then
    Tell(written, true)
  end
  return "written"
end

function Trades.Item(link)
  local found = Items.Find(link)
  if found and Items.Named(Items.Into(found)) then
    return Items.Resolve(link)
  end
  local name, quality = ItemInfo.Named(link)
  local item, kind = Items.Resolve(link, quality, name)
  return item, kind, item ~= nil and name ~= nil
end

function Trades.FromHistory(sort, guildId, eventId, item, kind, units, price, time)
  if time < Clock.Seconds() - Journal.DAYS * 86400 then
    return "refused"
  end
  if Seek(time, HoldsEvent, sort, guildId, eventId) then
    return "again"
  end
  if sort == BOUGHT then
    local day, i = Seek(time, Twin, guildId, item, units, price, true, nil, kind)
    if day then
      Take(day, i, eventId, true)
      return "matched"
    end
  elseif sort == SOLD then
    local day, i = Seek(time, SaleTwin, guildId, item, units, price, true, nil, kind)
    if day then
      Take(day, i, eventId, false)
      return "matched"
    end
  end
  return Written(sort, guildId, item, kind, units, price, time, eventId, false)
end

-- A sale of his, of any item, whose mail would bring that gold (`test(price)`), within `within` of the time, by the minute.
local function Paid(i, time, test, within)
  local s, _, _, _, _, p, t = Journal.Read(i)
  local gap = s == SOLD and test(p) and abs(t - (time - time % 60))
  return gap and gap <= (within or MATCH_S) and gap or nil
end

function Trades.SoldFor(time, test, within)
  local _, _, n = Seek(time, Paid, test, within)
  return n
end

function Trades.FromMail(guildId, item, kind, units, price, time, k)
  if time < Clock.Seconds() - Journal.DAYS * 86400 then
    return "refused"
  end
  local _, _, n = Seek(time, SaleTwin, guildId, item, units, price, false)
  if n >= k then
    return "again"
  end
  return Written(SOLD, guildId, item, kind, units, price, time, 0, true)
end

function Trades.Booked(trader, item, kind, stack, price, time)
  local guildId = Saved.World() and Traders.Guild(trader)
  if not guildId then
    return
  end
  local day, i = Seek(time, Twin, guildId, item, stack, price, false, nil, kind)
  if day then
    Journal.Open(day)
    local _, _, _, _, _, _, _, eventId = Journal.Read(i)
    Take(day, i, eventId, true)
  else
    Written(BOUGHT, guildId, item, kind, stack, price, time, 0, true)
  end
  Saved.Flush()
end

-- How long a listing runs: capture/Own's, which loads after this file.
local function RunS()
  return GM.Listed.RUN_S
end

-- Writes a listing's record unless `k` records of it stand already (the k-th alike listing of one list), alike
-- within `within` (LIST_MATCH_S).
local function Ensure(guildId, item, kind, units, price, put, k, live, within)
  local _, _, n = Seek(put, OpenListing, guildId, item, units, price, within, LIST_MATCH_S)
  return n < k and Written(LISTED, guildId, item, kind, units, price, put, 0, live) == "written"
end

-- How many listings of the guild's kept list up to the j-th are alike the j-th: its guild, item, units, price and
-- an end within `within` (LIST_MATCH_S).
local function Alike(j, item, stack, price, ends, within)
  within = within or LIST_MATCH_S
  local k = 0
  for at = 1, j do
    local it, _, st, pr, en = Own.Read(at)
    if st == stack and pr == price and abs(en - ends) <= within and Items.Into(it) == Items.Into(item) then
      k = k + 1
    end
  end
  return k
end

-- The j-th listing of the guild's kept list, which is open: its record written unless it stands. True where written.
local function RememberAt(guildId, j, run)
  local item, kind, stack, price, ends = Own.Read(j)
  return Ensure(guildId, item, kind, stack, price, ends - run, Alike(j, item, stack, price, ends), false)
end

function Trades.Remember(guildId)
  local written, run = 0, RunS()
  for j = 1, Own.Open(guildId) do
    if RememberAt(guildId, j, run) then
      written = written + 1
    end
    Own.Open(guildId)
  end
  return written
end

-- The lists kept before this UI load, a listing at a time: job.g the guild, job.j its listing.
local function RememberStep(job, deadline)
  local run = RunS()
  while job.g <= job.count do
    local guildId = job.guilds[job.g]
    while job.j <= Own.Open(guildId) do
      RememberAt(guildId, job.j, run)
      job.j = job.j + 1
      if Clock.Ms() >= deadline then
        Saved.Flush()
        return false
      end
    end
    job.g, job.j = job.g + 1, 1
  end
  Saved.Flush()
  return true
end

-- An open listing record alike, as a list's sighting saw it: one booked live is another posting's, since each
-- posting is booked once, as it goes through.
local function Sighted(i, put, guildId, item, units, price, within)
  local _, _, _, _, _, _, _, _, _, live = Journal.Read(i)
  return not live and OpenListing(i, put, guildId, item, units, price, within) or nil
end

-- A posting that went through: its record written unless a list read since it went up has written it already.
local function Posted(guildId, item, kind, stack, price)
  local now = Clock.Seconds()
  local _, _, n = Seek(now, Sighted, guildId, item, stack, price, MATCH_S, LIST_MATCH_S)
  if n == 0 then
    Written(LISTED, guildId, item, kind, stack, price, now, 0, true)
  end
  Saved.Flush()
end

local function Cancelled(guildId, item, kind, stack, price, ends)
  local now, put = Clock.Seconds(), ends - RunS()
  local day, i = Seek(put, OpenListing, guildId, item, stack, price, nil, LIST_MATCH_S, kind)
  if day then
    Journal.Open(day)
    local _, _, _, _, _, _, _, _, fair, live = Journal.Read(i)
    Journal.Set(i, Saved.Minutes(now), fair, live)
  else
    Journal.Add(LISTED, guildId, item, kind, stack, price, put, Saved.Minutes(now), 0, false)
  end
  Saved.Flush()
end

local function ListsRead(guildId)
  if Trades.Remember(guildId) > 0 then
    Saved.Flush()
  end
end

function Trades.SetFair(sort, guildId, item, units, price, time, eventId, fair, kind)
  local minute, at, atLive, atGrade = time - time % 60, nil, nil, -1
  for i = 1, Journal.Open(Saved.Days(time)) do
    local s, g, it, k, u, p, t, id, has, live = Journal.Read(i)
    if s == sort and g == guildId and it == item and u == units and p == price and t == minute and id == eventId then
      local grade = (k == kind and 2 or 0) + (has == 0 and 1 or 0)
      if grade > atGrade then
        at, atLive, atGrade = i, live, grade
      end
    end
  end
  local done = at ~= nil and Journal.Set(at, eventId, fair, atLive)
  if done then
    Saved.Flush()
  end
  return done
end

-- The walk naming the journal's nameless items, then folding purchases kept twice: { first, day, last, i, seen,
-- twins }.
local walk = nil

-- A purchase booked live with no event id that the history's purchase at (day, i) of the open cursor is, by Twin's
-- key: folded into it (the booking takes the event id, the history's record goes). Returns true where one was
-- folded; the cursor is spent either way.
local function FoldTwin(day, i)
  local _, guildId, item, _, units, price, time, eventId = Journal.Read(i)
  local twinDay, twinAt = Seek(time, Twin, guildId, item, units, price, true)
  if not twinDay then
    return false
  end
  Take(twinDay, twinAt, eventId, true)
  for j = 1, Journal.Open(day) do
    local s, g, _, _, _, _, t, id, _, l = Journal.Read(j)
    if s == BOUGHT and g == guildId and t == time and id == eventId and not l then
      Journal.Remove(j)
      return true
    end
  end
  return true
end

local function TwinStep(deadline)
  while walk.day >= walk.last do
    local n = Journal.Open(walk.day)
    while walk.i <= n do
      local sort, _, _, _, _, _, _, eventId, _, live = Journal.Read(walk.i)
      if sort == BOUGHT and eventId ~= 0 and not live then
        if FoldTwin(walk.day, walk.i) then
          walk.i = 0
        end
        n = Journal.Open(walk.day)
      end
      walk.i = walk.i + 1
      if Clock.Ms() >= deadline then
        return false
      end
    end
    walk.day, walk.i = walk.day - 1, 1
  end
  return true
end

local function NameStep(_, deadline)
  if walk.twins then
    if not TwinStep(deadline) then
      Saved.Flush()
      return false
    end
    Saved.Flush()
    walk = nil
    return true
  end
  while walk.day >= walk.last do
    local n = Journal.Open(walk.day)
    while walk.i <= n do
      local _, _, item, kind = Journal.Read(walk.i)
      walk.i = walk.i + 1
      local into = Items.Into(item)
      if not walk.seen[into] then
        walk.seen[into] = true
        if not Items.Named(into) then
          Trades.Item(Items.Link(into, into == item and kind or 1) or "")
        end
      end
      if Clock.Ms() >= deadline then
        Saved.Flush()
        return false
      end
    end
    walk.day, walk.i = walk.day - 1, 1
  end
  walk.twins, walk.day, walk.i = true, walk.first, 1
  Saved.Flush()
  return false
end

Loop.Needed("the journal", function()
  local newest = Saved.World() and Journal.Newest()
  if newest and not walk then
    walk = { first = newest, day = newest, last = newest - Journal.DAYS - 1, i = 1, seen = {},
      twins = false }
    Work.Add({ name = "journal: nameless items", rank = Work.BACKGROUND, step = NameStep })
  end
  if Saved.World() and rawget(GM, "Listed") then
    local guilds = {}
    Work.Add({ name = "journal: the lists kept before", rank = Work.BACKGROUND, step = RememberStep, guilds = guilds,
      count = Own.Guilds(guilds), g = 1, j = 1 })
  end
end)

Signal.On(Loop.LOADED, function()
  if Saved.World() then
    Journal.Retain(Clock.Seconds())
  end
  if rawget(GM, "Purchases") then      -- capture/Purchases declares the signal; a build without it books nothing live
    Signal.On("purchase booked", Trades.Booked)
  end
  if rawget(GM, "Listed") then         -- capture/Own declares these; a build without it keeps no listings
    Signal.On("own listing posted", Posted)
    Signal.On("own listing cancelled", Cancelled)
    Signal.On("own listings read", ListsRead)
    Signal.On("read ended", ListsRead)  -- a read of his guild's trader hands facts/Own the listings of his it shows
  end
end)

GM.Trades = Trades
