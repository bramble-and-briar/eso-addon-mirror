-- TraderScale: the traders' table's Sold and its busy line: how a district's estimates stand to the truth where a
-- trader of his own stands there, and which traders sell at or above the busiest third. The traders' table
-- (facts/TraderTable) binds its arrays here once and works the scales out as each making ends; its own Sold, Busy,
-- Known and Rescale are these. Nothing is saved.
--
--   TraderScale.Bind(place, own, source, traffic, measured, basis)   the table's arrays by trader (they stay the
--                                 same tables for good) and its Basis(trader, taken) -> hours, pairs
--   TraderScale.Known(fn)         fn(guildId, from, to) -> the guild's sales in those seconds, his own left out, or
--                                 nothing where its history kept does not hold them all (TraderTable.Known)
--   TraderScale.Make(count)       works the districts' scales out anew over traders 1 to count (TraderTable.Rescale)
--   TraderScale.Sold(trader) -> figure, scale     (TraderTable.Sold)
--   TraderScale.Busy(trader) -> true or false     (TraderTable.Busy)
--   TraderScale.Line() -> the busy line, or nothing with fewer than BUSY_FROM traders whose figure scans saw
--   TraderScale.Reset(count)      a world opened: nothing of the last one stands
--
-- How each figure is made:
--   scale     each trader of his own with a measured traffic speaks for its district, with its lines' figure alone
--             (the open window left out, as RealRate reads the lines' hours only), and its guild's real rate over
--             the hours of the lines its traffic takes (Known: the sales its history holds in their windows, his
--             own left out, as his own listings are left out of the traffic; an hour two windows share counted
--             once), where both are above nothing (a ratio needs both, and no sale read in hours its own scans saw
--             listings go speaks of a history not read). The scale is their real rates summed over their traffics
--             summed, so each guild's sales count once whatever their number; every other trader of the district
--             sells its traffic times it (Sold). A trader of his own is never scaled: the Scans show its guild's
--             real rate beside its estimate (GuildSales). A district with no such trader, and a trader standing
--             alone, sell their traffic times the pooled scale: every speaker of his, wherever it stands (a trader
--             of his standing alone too), its real rate summed over its traffic summed, so each of his guilds
--             counts once (James, 2026-12-12, of the district report's 2a: "yea go with that recommendation": his
--             towns keep their own scale and every other town takes the one from all his guilds, so the column
--             compares across towns). With no speaker anywhere, traffic alone. Only Sold and Busy read it: the
--             rank, and so every price, takes the traffic alone, the one measure every trader has. Its real sales
--             are of the guild's kept sums at the time, so a sale read since moves it at the next whole read or
--             making of those sums
--   busy      the lowest Sold of the busiest third of the measured and at-least traders (the old add-on's rule),
--             worked out again when a Sold moved; a guessed or size-only figure never joins it nor is coloured
local GM = GuildMarket
local Traders = GM.Traders
local TraderTell = GM.TraderTell

local TraderScale = {}

local MEASURED, ATLEAST = 1, 2              -- (TraderTable's, which loads after this file)
local BUSY_FROM = 3

local ceil, sort = math.ceil, table.sort

local place, own, source, traffic, measured, basis = nil, nil, nil, nil, nil, nil
local count = 0
local sold, scaled, real = {}, {}, {}  -- by trader: its Sold, the scale that made it, its real rate where it speaks
local realSum, trafficSum = {}, {}     -- by district (its first trader): its speakers' real rates and traffics summed
local pooled = nil                     -- every speaker's real rates summed over their traffics summed; nil: none
local known = nil                      -- TraderScale.Known's function
local spans, soldVersion = {}, 0      -- scratch: the lines a traffic takes; what moves Busy
local busyLine, busyVersion, busyFigures = nil, -1, {}

function TraderScale.Bind(placeOf, ownOf, sourceOf, trafficOf, measuredOf, basisOf)
  place, own, source, traffic, measured, basis = placeOf, ownOf, sourceOf, trafficOf, measuredOf, basisOf
end

function TraderScale.Known(fn)
  known = fn
end

function TraderScale.Sold(trader)
  return sold[trader], scaled[trader]
end

-- A trader's guild's real rate a day over the windows of the lines its traffic takes, newest first, each window
-- cut where the newer one begins; nil where Known holds not all of them.
local function RealRate(trader)
  local _, pairs = basis(trader, spans)
  local guildId = Traders.Guild(trader)
  local sales, seconds, newer = 0, 0, math.huge
  for k = 1, pairs do
    local at, window = Traders.Line(trader, spans[k])
    local from, to = at - window * 3600, at < newer and at or newer
    if to > from then
      local n = known(guildId, from, to)
      if not n then
        return nil
      end
      sales, seconds = sales + n, seconds + to - from
    end
    newer = from < newer and from or newer
  end
  return seconds > 0 and 86400 * sales / seconds or nil
end

function TraderScale.Make(n)
  count = n
  for t = 1, count do
    realSum[t], trafficSum[t] = nil, nil
  end
  local moves, allReal, allTraffic = false, 0, 0
  for t = 1, count do
    local d, rate = place[t], nil
    if known and own[t] == 1 and source[t] == MEASURED and measured[t] > 0 then
      rate = RealRate(t)
      rate = rate and rate > 0 and rate or nil
    end
    moves = moves or rate ~= real[t]
    real[t] = rate
    if rate then
      allReal, allTraffic = allReal + rate, allTraffic + measured[t]
      if d ~= 0 then
        realSum[d], trafficSum[d] = (realSum[d] or 0) + rate, (trafficSum[d] or 0) + measured[t]
      end
    end
  end
  local pool = allTraffic > 0 and allReal / allTraffic or nil
  moves, pooled = moves or pool ~= pooled, pool
  for t = 1, count do
    local d = place[t]
    local scale = own[t] ~= 1 and traffic[t] and (d ~= 0 and trafficSum[d] and realSum[d] / trafficSum[d] or pooled)
      or nil
    local figure = traffic[t] and traffic[t] * (scale or 1)
    if figure ~= sold[t] or scale ~= scaled[t] then
      sold[t], scaled[t], soldVersion, moves = figure, scale, soldVersion + 1, true
    end
  end
  if moves then
    TraderTell.Scales(count, place, trafficSum, realSum, real, measured, scaled, pooled)
  end
end

function TraderScale.Line()
  if busyVersion ~= soldVersion then
    busyVersion = soldVersion
    local n = 0
    for t = 1, count do
      if sold[t] and source[t] <= ATLEAST then
        n = n + 1
        busyFigures[n] = sold[t]
      end
    end
    for i = n + 1, #busyFigures do
      busyFigures[i] = nil
    end
    sort(busyFigures)
    busyLine = n >= BUSY_FROM and busyFigures[n - ceil(n / 3) + 1] or nil
  end
  return busyLine
end

function TraderScale.Busy(trader)
  local line = TraderScale.Line()
  local mine = source[trader] and source[trader] <= ATLEAST and sold[trader]
  return line ~= nil and mine and mine >= line or false
end

function TraderScale.Reset(n)
  for t = 1, n do
    sold[t], scaled[t], real[t] = nil, nil, nil
  end
  count, soldVersion, pooled = 0, soldVersion + 1, nil
end

GM.TraderScale = TraderScale
