-- Trades: the player's own trades into the journal (facts/Journal), each once. A purchase is booked live at the
-- trader (capture/Purchases' "purchase booked") and, where the trader is of one of his guilds, read again later
-- from that guild's history with him as the buyer: the two are one trade. An own sale comes from the history alone.
--
--   Trades.KEPT    "trade kept" (sort, guildId, item, kind, units, price, time, eventId): a trade was written, or
--                  took its event id or its booking; whoever knows its Fair Price sets it with SetFair
--   Trades.FromHistory(sort, guildId, eventId, item, kind, units, price, time) -> "written", "again", "matched"
--                  or "refused"
--                  a purchase (Journal.BOUGHT) or an own sale (Journal.SOLD) the history holds. "again": a trade of
--                  that guild and sort holds the event id. "matched": a purchase booked live with no event id yet,
--                  of that guild, item, units and price within MATCH_S of the event, took the id (the nearest in
--                  time). "written": a new trade. A trade older than Journal.DAYS is refused. The caller ends
--                  its step with Saved.Flush
--   Trades.Booked(trader, item, kind, stack, price, time)
--                  the listener of "purchase booked": a trade of that guild read from the history, not yet booked,
--                  of the item, units and price within MATCH_S, is this purchase and is marked booked; else a new
--                  trade with no event id. Ends with Saved.Flush
--   Trades.SetFair(sort, guildId, item, units, price, time, eventId, fair) -> true or false
--                  sets the Fair Price for one of the trade KEPT named
--   Trades.MATCH_S 600: a booking and its history event lie within ten minutes of each other
--
-- Items are compared through Items.Into, so a purchase booked under an item since folded is still that item.
-- Subscribes to "purchase booked" as the add-on loads (capture/Purchases, GM.Purchases, loads after this file and
-- declares it; where the add-on has no GM.Purchases nothing is subscribed); sets the journal's retention then.
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Loop = GM.Loop
local Saved = GM.Saved
local Items = GM.Items
local Traders = GM.Traders
local Journal = GM.Journal

local Trades = {}

Trades.KEPT = "trade kept"
Trades.MATCH_S = 600
Signal.Declare(Trades.KEPT)

local MATCH_S = Trades.MATCH_S
local BOUGHT = Journal.BOUGHT
local floor, abs = math.floor, math.abs

-- The trade of the window [time - MATCH_S, time + MATCH_S] that `test` takes, nearest in time: its day and place.
local function Seek(time, test, a, b, c, d, e)
  local bestDay, bestAt, bestGap = nil, nil, nil
  for day = Saved.Days(time - MATCH_S), Saved.Days(time + MATCH_S) do
    for i = 1, Journal.Open(day) do
      local gap = test(i, time, a, b, c, d, e)
      if gap and (not bestGap or gap < bestGap) then
        bestDay, bestAt, bestGap = day, i, gap
      end
    end
  end
  return bestDay, bestAt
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

local function Tell(i)
  local sort, guildId, item, kind, units, price, time, eventId = Journal.Read(i)
  Signal.Emit(Trades.KEPT, sort, guildId, item, kind, units, price, time, eventId)
end

-- Sets a found trade's event id and booking, keeps its Fair Price, and tells it.
local function Take(day, i, eventId, live)
  Journal.Open(day)
  local _, _, _, _, _, _, time, _, fair = Journal.Read(i)
  Journal.Set(i, eventId, fair, live)
  for j = 1, Journal.Open(day) do
    local _, _, _, _, _, _, t, id, _, l = Journal.Read(j)
    if t == time and id == eventId and l == live then
      return Tell(j)
    end
  end
end

local function Written(sort, guildId, item, kind, units, price, time, eventId, live)
  if not Journal.Add(sort, guildId, item, kind, units, price, time, eventId, 0, live) then
    return "refused"
  end
  local minute = time - time % 60
  for j = 1, Journal.Open(Saved.Days(time)) do
    local _, _, _, _, _, _, t, id, _, l = Journal.Read(j)
    if t == minute and id == eventId and l == live then
      Tell(j)
      break
    end
  end
  return "written"
end

function Trades.FromHistory(sort, guildId, eventId, item, kind, units, price, time)
  if time < Clock.Seconds() - Journal.DAYS * 86400 then
    return "refused"
  end
  if Seek(time, HoldsEvent, sort, guildId, eventId) then
    return "again"
  end
  if sort == BOUGHT then
    local day, i = Seek(time, Twin, guildId, item, units, price, true)
    if day then
      Take(day, i, eventId, true)
      return "matched"
    end
  end
  return Written(sort, guildId, item, kind, units, price, time, eventId, false)
end

function Trades.Booked(trader, item, kind, stack, price, time)
  local guildId = Saved.World() and Traders.Guild(trader)
  if not guildId then
    return
  end
  local day, i = Seek(time, Twin, guildId, item, stack, price, false)
  if day then
    Journal.Open(day)
    local _, _, _, _, _, _, _, eventId = Journal.Read(i)
    Take(day, i, eventId, true)
  else
    Written(BOUGHT, guildId, item, kind, stack, price, time, 0, true)
  end
  Saved.Flush()
end

function Trades.SetFair(sort, guildId, item, units, price, time, eventId, fair)
  local minute = time - time % 60
  local day = Saved.Days(time)
  for i = 1, Journal.Open(day) do
    local s, g, it, _, u, p, t, id, _, live = Journal.Read(i)
    if s == sort and g == guildId and it == item and u == units and p == price and t == minute and id == eventId then
      local done = Journal.Set(i, eventId, fair, live)
      Saved.Flush()
      return done
    end
  end
  return false
end

Signal.On(Loop.LOADED, function()
  if Saved.World() then
    Journal.Retain(Clock.Seconds())
  end
  if rawget(GM, "Purchases") then      -- capture/Purchases declares the signal; a build without it books nothing live
    Signal.On("purchase booked", Trades.Booked)
  end
end)

GM.Trades = Trades
