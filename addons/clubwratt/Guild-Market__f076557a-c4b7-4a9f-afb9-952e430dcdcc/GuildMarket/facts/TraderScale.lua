-- TraderScale: the traders' table's Sold and its busy line: how a district's estimates stand to the truth where a
-- trader of his own stands there, and which traders sell in the upper group of the natural break. The traders'
-- table (facts/TraderTable) binds its arrays here once and works the scales out as each making ends; its own Sold,
-- Busy, BusyLine, Known and Rescale are these. Nothing is saved.
--
--   TraderScale.Bind(place, own, source, traffic, measured, basis)   the table's arrays by trader (they stay the
--                                 same tables for good) and its Basis(trader, taken) -> hours, pairs
--   TraderScale.Known(fn, whole)  fn(guildId, from, to) -> the guild's sales in those seconds, his own left out, or
--                                 nothing where its history kept does not hold them all; whole() -> true where the
--                                 sums fn reads are made for the facts open (TraderTable.Known)
--   TraderScale.Make(count)       works the districts' scales out anew over traders 1 to count (TraderTable.Rescale)
--   TraderScale.Sold(trader) -> figure, scale     (TraderTable.Sold)
--   TraderScale.Of(trader) -> scale   the scale another's trader standing where it stands takes, whoever's it is:
--                                 its district's where a trader of his speaks there, else the pooled one; nothing
--                                 with no speaker anywhere
--   TraderScale.Busy(trader) -> true or false     (TraderTable.Busy)
--   TraderScale.Line() -> line, busy, voters, settled   the busy line (nothing where none), how many traders are
--                                 busy, how many vote, and whether the figures are settled (below)
--   TraderScale.BUSY_FROM         the voters a line needs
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
--   vote      what a trader is judged busy by, for a measured or at-least trader with a figure (a guessed or
--             size-only one neither votes nor is coloured): its Sold; for a trader of his own, the figure every
--             other trader's Sold aims at: its guild's real rate over the hours of its lines where it is known
--             (RealRate), else its traffic times its district's scale as any other trader's. The figures are
--             settled where Known is handed in and the sums it reads are whole (whole()). Before that (a UI
--             load's first making, his guilds' sales not yet walked: tens of seconds on his console) no real rate
--             and no scale is known, so every trader, his own too, votes with its traffic alone: one footing,
--             and the break, which a common factor does not move, makes about the busy set the settled figures
--             will, so the Busy Traders tick and the teal stand from the first making; the log's line (S08) waits
--             for the settled figures
--   busy      the exact two-class natural break of the votes (Jenks; the same split as Otsu's threshold): of the
--             splits of the sorted votes between two unequal figures, the one whose two groups are each most alike
--             inside (the least summed squared spread within them, the most between: low^2/k + high^2/(n-k) over
--             the sums of each side); on an exact tie, the higher. The line is the lowest vote of the upper group,
--             and a trader is busy at or above it. No line with fewer than BUSY_FROM voters (a split needs two
--             sides, and one of them two), nor where every vote is the same. Made again only where a vote, and so
--             a figure, a source or the set of voters, moved (votesVersion), into one scratch array
local GM = GuildMarket
local Traders = GM.Traders
local TraderTell = GM.TraderTell

local TraderScale = {}

local MEASURED, ATLEAST = 1, 2              -- (TraderTable's, which loads after this file)
TraderScale.BUSY_FROM = 3                   -- the voters a split needs: two sides, one of them of two
local BUSY_FROM = TraderScale.BUSY_FROM

local sort = table.sort

local place, own, source, traffic, measured, basis = nil, nil, nil, nil, nil, nil
local count = 0
local sold, scaled, real = {}, {}, {}  -- by trader: its Sold, the scale that made it, its real rate where it speaks
local realSum, trafficSum = {}, {}     -- by district (its first trader): its speakers' real rates and traffics summed
local pooled = nil                     -- every speaker's real rates summed over their traffics summed; nil: none
local known, whole = nil, nil          -- TraderScale.Known's functions
local settled = false                  -- the last making's figures are settled: no Known, or its sums whole
local votes, votesVersion = {}, 0     -- by trader: what it is judged busy by (nil: no vote); moves with any vote
local spans = {}                       -- scratch: the lines a traffic takes
local busyLine, busyCount, voters, busyVersion, busyFigures = nil, 0, 0, -1, {}

function TraderScale.Bind(placeOf, ownOf, sourceOf, trafficOf, measuredOf, basisOf)
  place, own, source, traffic, measured, basis = placeOf, ownOf, sourceOf, trafficOf, measuredOf, basisOf
end

function TraderScale.Known(fn, wholeFn)
  known, whole = fn, wholeFn
end

function TraderScale.Sold(trader)
  return sold[trader], scaled[trader]
end

function TraderScale.Of(trader)
  local d = place[trader]
  return d and d ~= 0 and trafficSum[d] and realSum[d] / trafficSum[d] or pooled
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
  settled = not known or whole() == true
  for t = 1, count do
    local mine = own[t] == 1
    local district = traffic[t] and TraderScale.Of(t) or nil
    local scale = not mine and district or nil
    local figure = traffic[t] and traffic[t] * (scale or 1)
    if figure ~= sold[t] or scale ~= scaled[t] then
      sold[t], scaled[t], moves = figure, scale, true
    end
    local vote = figure and source[t] <= ATLEAST
      and (mine and (real[t] or traffic[t] * (district or 1)) or figure) or nil
    if vote ~= votes[t] then
      votes[t], votesVersion = vote, votesVersion + 1
    end
  end
  if moves then
    TraderTell.Scales(count, place, trafficSum, realSum, real, measured, scaled, pooled)
  end
  if settled then
    TraderTell.Sources(count, source, traffic, measured, TraderScale.Line())
  end
end

-- The natural break of the sorted x[1..n]: the line (the lowest of the upper group) and the upper group's size;
-- nothing and 0 where no split stands (the header says when).
local function Break(x, n)
  if n < BUSY_FROM then
    return nil, 0
  end
  local total = 0
  for i = 1, n do
    total = total + x[i]
  end
  local best, at, low = -1, nil, 0
  for k = 1, n - 1 do
    low = low + x[k]
    if x[k] < x[k + 1] then
      local high = total - low
      local between = low * low / k + high * high / (n - k)
      if between >= best then
        best, at = between, k
      end
    end
  end
  if not at then
    return nil, 0
  end
  return x[at + 1], n - at
end

function TraderScale.Line()
  if busyVersion ~= votesVersion then
    busyVersion = votesVersion
    local n = 0
    for t = 1, count do
      if votes[t] then
        n = n + 1
        busyFigures[n] = votes[t]
      end
    end
    for i = n + 1, #busyFigures do
      busyFigures[i] = nil
    end
    sort(busyFigures)
    voters = n
    busyLine, busyCount = Break(busyFigures, n)
  end
  return busyLine, busyCount, voters, settled
end

function TraderScale.Busy(trader)
  local line, vote = TraderScale.Line(), votes[trader]
  return line ~= nil and vote ~= nil and vote >= line
end

function TraderScale.Reset(n)
  for t = 1, n do
    sold[t], scaled[t], real[t], votes[t] = nil, nil, nil, nil
  end
  count, votesVersion, pooled, settled = 0, votesVersion + 1, nil, false
end

GM.TraderScale = TraderScale
