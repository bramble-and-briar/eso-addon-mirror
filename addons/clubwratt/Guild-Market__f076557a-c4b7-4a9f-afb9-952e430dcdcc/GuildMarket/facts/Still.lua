-- Still: when a standing listing was last seen standing, and how likely it is still there: the one measure the
-- pages' Relevant filter, the Seen cell's colour and the scan bar read, so none of them can say otherwise. Reads
-- Traders only; makes no table and no string.
--
--   Still.FRESH                      0.5, the cut of Still.Fresh: a definition, the ratio's midpoint, "seen standing
--                                    for longer than it has gone unseen since"
--   Still.Of(put, seen, now) -> r    how likely a listing put up at `put` and last seen standing at `seen` is still
--                                    there at `now`: a / (a + s), a = seen - put (how long it was seen standing),
--                                    s = now - seen (how long since); 1 where s <= 0, 0 where a <= 0. The same
--                                    formula speaks for a stretch of listing age g last covered s ago (a = g - s)
--   Still.Fresh(r) -> true or false  r at or above Still.FRESH: more likely still there than the cut
--   Still.There(put, seen, now) -> true or false   Still.Fresh of Still.Of: the one test of "likely still there"
--                                    the Relevant filters and the Seen cells' colour both read
--   Still.Covered(trader, put) -> seconds
--                                    the latest proving read after `put` that covered a listing put up then: the
--                                    trader's last whole read where it is later, or a later partial read whose range
--                                    reached that deep (0 < since <= put); 0 where none
--   Still.Newest(trader) -> seconds  the trader's latest proving read (its last whole read, or a partial read with a
--                                    range); 0 none
--   Still.SeenAt(trader, put, openTrader, openBegan) -> seconds
--                                    when a standing listing put up at `put` was last seen standing: Still.Covered
--                                    where not 0; else the earliest read of the trader of any kind after `put` that
--                                    is kept (a partial read with a range or none, a search's sighting): a read
--                                    showed it, and none before its put-up could; else, at the trader whose read is
--                                    open (`openTrader`, from Reads.Began), that read's begin; else its put-up.
--                                    Never earlier than its put-up taken half an hour early
--   Still.Followups(trader, put) -> n
--                                    how many proving reads covered a listing put up at `put` after its put-up: the
--                                    whole reads' lines, the whole read no kept line stands for (a trader's first,
--                                    which writes none; after a later one, the one the oldest line's window opens at,
--                                    taken at the earliest its window allows), and the partial reads whose range
--                                    reached it. Under 2: never followed up since the read that found it. A lower
--                                    bound: partial reads before the last whole read are let go at it (Traders.Whole)
--
-- Times are seconds. `put` is a listing's end less 30 days (an end is kept to the nearest hour, Saved.Hours), so it
-- was put up within half an hour of `put`: a read counts as after its put-up where it is later than `put` less half
-- an hour. A read kept to its minute (a partial read, a whole read's line, a sighting) is read as its minute's last
-- second.
local GM = GuildMarket
local Traders = GM.Traders

local Still = {}

Still.FRESH = 0.5

local HALF_HOUR = 1800          -- an end is kept to the nearest hour: the put-up is known to half an hour
local MINUTE_END = 59           -- a time kept to its minute is read as that minute's last second

function Still.Of(put, seen, now)
  local s = now - seen
  if s <= 0 then
    return 1
  end
  local a = seen - put
  if a <= 0 then
    return 0
  end
  return a / (a + s)
end

function Still.Fresh(r)
  return r >= Still.FRESH
end

function Still.There(put, seen, now)
  return Still.Fresh(Still.Of(put, seen, now))
end

function Still.Covered(trader, put)
  local early = put - HALF_HOUR
  local whole = Traders.Info(trader)
  local seen = whole > early and whole or 0
  for p = 1, Traders.Partials(trader) do
    local at, since = Traders.Partial(trader, p)
    at = at + MINUTE_END
    if since > 0 and since <= put and at > early and at > seen then
      seen = at
    end
  end
  return seen
end

function Still.Newest(trader)
  local newest = Traders.Info(trader)
  for p = 1, Traders.Partials(trader) do
    local at, since = Traders.Partial(trader, p)
    if since > 0 and at + MINUTE_END > newest then
      newest = at + MINUTE_END
    end
  end
  return newest
end

-- The earliest read of the trader kept after `early`, of any kind; 0 none.
local function Earliest(trader, early)
  local first = 0
  for p = 1, Traders.Partials(trader) do
    local at = Traders.Partial(trader, p) + MINUTE_END
    if at > early and (first == 0 or at < first) then
      first = at
    end
  end
  for k = 1, Traders.Sightings(trader) do
    local _, at = Traders.Sighting(trader, k)
    at = at + MINUTE_END
    if at > early and (first == 0 or at < first) then
      first = at
    end
  end
  return first
end

function Still.SeenAt(trader, put, openTrader, openBegan)
  local seen = Still.Covered(trader, put)
  if seen > 0 then
    return seen
  end
  local early = put - HALF_HOUR
  seen = Earliest(trader, early)
  if seen > 0 then
    return seen
  end
  if trader == openTrader and openBegan > early then
    return openBegan
  end
  return early
end

-- The whole read no kept line stands for: with no line, the trader's last whole read (its first writes none); else
-- the one the oldest line's window opens at, where that was a whole read (AFTER_WHOLE; a line a build before wrote,
-- by having no OLD_PARTIAL: no partial read since and a whole read before), at the earliest it can have been (a
-- window is whole hours rounded up). 0 where none.
local function Unlined(trader, lines)
  if lines == 0 then
    return (Traders.Info(trader))
  end
  local at, window, _, _, _, _, _, flags = Traders.Line(trader, lines)
  if flags % 16 >= Traders.AFTER_WHOLE or flags % 2 < Traders.OLD_PARTIAL then
    return at - window * 3600
  end
  return 0
end

function Still.Followups(trader, put)
  local early = put - HALF_HOUR
  local count, lines = 0, Traders.Lines(trader)
  for i = 1, lines do
    if Traders.Line(trader, i) + MINUTE_END > early then
      count = count + 1
    end
  end
  if Unlined(trader, lines) > early then
    count = count + 1
  end
  for p = 1, Traders.Partials(trader) do
    local at, since = Traders.Partial(trader, p)
    if since > 0 and since <= put and at + MINUTE_END > early then
      count = count + 1
    end
  end
  return count
end

GM.Still = Still
