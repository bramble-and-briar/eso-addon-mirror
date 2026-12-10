-- TraderTable: what every item's figures share about the traders, derived from each trader's whole reads' lines
-- and from where it stands. It is made anew whenever "read ended" says a whole read landed, and holds arrays by
-- trader number, so a rule reads a trader's figure with one index and nothing is made a call.
--
--   TraderTable.Rank(trader) -> 0 to 1   where the trader's traffic ranks among the traders with a figure: the
--                                        share of them it is at or above, in twentieths (the busiest 1); 0.5 with
--                                        no figure yet
--   TraderTable.Near(traderA, traderB)   true where the two stand in the same place, so a shopper at one sees
--                                        the other's prices
--   TraderTable.Traffic(trader)          its traffic: listings likely sold a day, over its newest whole reads
--                                        compared (below); nothing with no figure (every traffic is an estimate
--                                        from goings: the Scans' "~"; a guild's real rate is GuildSales' salesDay)
--   TraderTable.Basis(trader, taken) -> hours, pairs   what its traffic rests on: the hours of the comparisons
--                                        taken and how many; nothing where it has no traffic. Worked out at the
--                                        call from the same lines, so nothing is held for it. Given a table
--                                        `taken`, puts in taken[1..pairs] the numbers of those lines (Traders.Line)
--   TraderTable.Compares(trader, i)      true where the trader's line i compares its whole read with the whole
--                                        read before it (below), so what went between them went from the store
--   TraderTable.Busy(trader) -> true or false   whether its traffic is at or above the busy line: the lowest
--                                        traffic of the busiest third of the traders that have one (the old
--                                        add-on's rule); false with no figure, and for every trader while fewer
--                                        than three have one
--   TraderTable.Arrays() -> rank, turn, place, watch3, watch28, own
--                                        the arrays by trader number that Evidence's `In` names traderRank,
--                                        traderTurn, traderPlace, traderWatch3, traderWatch28 and traderOwn.
--                                        They stay the same six tables for good. rank and turn hold nil for a
--                                        trader with no figure; the two watch arrays are good for a trader once
--                                        TraderTable.Watch(trader) was called at the hour set
--   TraderTable.Shared() -> turnMid, watched, recent, ownGuilds
--                                        what Evidence's `In` names so: the median trader's turnover a day (0.08
--                                        with none), the traders of other guilds with a watch figure, those of
--                                        them watched in the last 72 hours, the player's guilds (1 at the least)
--   TraderTable.At(now)                  sets the hour the clock figures are for (the hours under watch, `watched`
--                                        and `recent`): the hour `now` falls in, read at its end. Makes the table
--                                        where a world was opened since, or where the trader week of `now` began
--                                        at another time than the one the table was made for (Stands.Began)
--   TraderTable.Watch(trader)            works out that trader's hours under watch for the hour set, where they
--                                        are of another hour
--   TraderTable.Make(now)                makes every figure anew from the facts; moves the hour on where `now`
--                                        is past it. A whole read's end does this with the read's time
--   TraderTable.Own(guildId, own)        the caller that knows the player's guilds names each (not saved: said
--                                        again each session). A trader's guild whose sales history was
--                                        read is the player's without being named
--   TraderTable.Version()                rises whenever any figure of the table moved
--   TraderTable.Moved(trader)            the version at which that trader's own figures last moved (its rank,
--                                        turnover, district, own flag or lines): 0 never. What was derived from a
--                                        trader's figures before that is stale
--   TraderTable.SharedVersion()          the version at which a figure of Shared() last moved: what was derived
--                                        before that is stale whatever its traders
--
-- How each figure is made (the old add-on's two traffic figures, rule digest 2.5, without their clock):
--   A line compares a whole read with the read before it. It compares two whole reads (Compares) where its flags
--   lack OLD_PARTIAL; or where they have it and an older line is kept, since lines are written only at whole reads,
--   so a whole read stood before it and partial reads between only added listings, proving nothing gone; or, for
--   the oldest line kept with the flag, where the listings known before held COVER of those the whole read found.
--   That oldest line is a trader's first whole read after stopped ones (it compares the stopped reads' few pages:
--   Harbingers of Light, 300 of 5520) or its second with stopped ones between, and the saved line does not say
--   which: a store's own size moves by a few hundredths over hours, a stopped read's pages are a part of it
--   turn      over the newest five lines that compare two whole reads with no partial read between them (flags
--             without OLD_PARTIAL) and had listings: (went + new) / 2 over (before x window hours / 24), held at
--             0.3 a day. A partial read's finds were not watched the whole window, so they would swell `before`
--   traffic   over the newest five lines that compare two whole reads (Compares), had listings and span LEAST_H
--             hours or more: 24 x likely sold / their window hours. Partial reads between count: what they added
--             and went before the whole read went in the window. A line's window is its hours rounded up, so one
--             of 1 can be minutes (Harbingers of Light's, 4 minutes); from LEAST_H (3, a watch of more than 2
--             hours) the rounding puts the rate under by a third at the most, less as the watch grows. Nothing
--             sold over such lines is a true zero. No correction is made for the sales never seen (a listing put
--             up and sold between two reads): the one estimate the console's log sets against a guild's own
--             rate from a pair of whole reads (hours inferred) read over that rate, not under
--   Both, and so the rank, the busy line and every figure made from them, take only the lines of this trader
--   week: a line whose read before it began (its time less its window) at or after the week's beginning
--   (Stands.Began), both reads made where the guild stood this week. Each week the guilds bid for the stalls, so
--   a line astride the change, or of a week before, may speak of another stall; it is kept (Traders) and not used
--   here (James: "We want to keep all the data but not use it in the places where we don't know if it
--   applies"). With no week ever noted (no Smart Trader) no change is known, and every line is taken
--   rank      the traders with a traffic at or under its own, as a share of the traders with one, rounded up
--             to a twentieth: a trader that passes another, or a new trader among them, then moves the rank of
--             the few that cross a twentieth and not of every trader between
--   district  the number of the first trader whose place text is the same, where two or more share it; else 0
--   watch3    over its lines, the hours of [at - window, at] inside the last 72, x share, each hour weighed
--             e^(-hours ago / 48); share is 1, or min(1, before / (stayed + new)) on a line with a partial read
--             before it
--   watch28   the same hours inside the last 28 days, unweighed
-- The clock figures are worked out for the end of the hour set, so they stand for an hour and a derivation in
-- that hour gives the same figures whenever it runs.
--
-- Nothing is saved. Reads is told to weigh a going's cheaper copies by Rank and Near where its caller hands in
-- no functions of its own.
local GM = GuildMarket
local Signal = GM.Signal
local Saved = GM.Saved
local Sales = GM.Sales
local Traders = GM.Traders
local Reads = GM.Reads
local Stands = GM.Stands

local TraderTable = {}

local TAKEN = 5               -- the newest lines a turnover or a traffic is made from
local TURN_MOST = 0.3         -- a turnover is held at this a day
local TURN_MID = 0.08         -- the median turnover where no trader has one
local LEAST_H = 3             -- a line's window, in hours rounded up, that a traffic takes: a watch of over 2 hours
local COVER = 0.9             -- the share of the store the oldest flagged line must have known to compare whole reads
local TAU_H, HORIZON_H, FLAT_H = 48, 72, 28 * 24
local UNKNOWN_RANK = 0.5
local RANK_STEPS = 20         -- a rank is a whole number of these parts
local OLD_PARTIAL = Traders.OLD_PARTIAL

local floor, ceil, exp, sort = math.floor, math.ceil, math.exp, table.sort

local rank, turn, place, watch3, watch28, own = {}, {}, {}, {}, {}, {}
local traffic, newest, lines, moved, watchHour = {}, {}, {}, {}, {}
local named = {}              -- guild id -> true for a guild the caller named as the player's
local count = 0               -- traders the arrays hold
local turnMid, watched, recent, ownGuilds = TURN_MID, 0, 0, 1
local version, sharedVersion = 0, 0
local hour = nil              -- the hour the clock figures are for
local made = false
local began = nil             -- when the trader week the figures are of began (Stands.Began); nil: none known
local byPlace, sorted, ranges = {}, {}, {}
local newPlace, newRank = {}, {}

function TraderTable.Rank(trader)
  return rank[trader] or UNKNOWN_RANK
end

function TraderTable.Near(traderA, traderB)
  local district = place[traderA]
  return district ~= nil and district ~= 0 and district == place[traderB]
end

function TraderTable.Traffic(trader)
  return traffic[trader]
end

function TraderTable.Arrays()
  return rank, turn, place, watch3, watch28, own
end

function TraderTable.Shared()
  return turnMid, watched, recent, ownGuilds
end

function TraderTable.Version()
  return version
end

function TraderTable.Moved(trader)
  return moved[trader] or 0
end

function TraderTable.SharedVersion()
  return sharedVersion
end

function TraderTable.Own(guildId, isOwn)
  named[guildId] = isOwn and true or nil
end

-- The share of a line's window under watch: all of it, or what the known listings were of those it showed where
-- a partial read stood before it.
local function Share(flags, before, stayed, new)
  if flags % 2 >= OLD_PARTIAL and stayed + new > 0 and before < stayed + new then
    return before / (stayed + new)
  end
  return 1
end

-- Whether line i of a trader's n compares its whole read with a whole read before it (the header says how).
local function FromWhole(i, n, flags, before, stayed, new)
  return flags % 2 < OLD_PARTIAL or i < n or before >= COVER * (stayed + new)
end

function TraderTable.Compares(trader, i)
  local n = Traders.Lines(trader)
  if i < 1 or i > n then
    return false
  end
  local _, _, before, stayed, _, _, new, flags = Traders.Line(trader, i)
  return FromWhole(i, n, flags, before, stayed, new)
end

-- A trader's turnover and traffic from its newest lines of this trader week (the header says which each takes),
-- and the hours and lines the traffic rests on; nil for a figure it has no such line for.
-- A line's window is whole hours rounded up, so its time less its window is at or before the read before it.
local function OfLines(trader, n, taken)
  local movedSum, exposure, turns = 0, 0, 0
  local sold, hours, pairs = 0, 0, 0
  for i = 1, n do
    local at, window, before, stayed, went, _, new, flags, likely = Traders.Line(trader, i)
    if began and at - window * 3600 < began then
      break
    end
    if before > 0 and flags % 2 < OLD_PARTIAL and turns < TAKEN then
      turns = turns + 1
      movedSum, exposure = movedSum + (went + new) / 2, exposure + before * window / 24
    end
    if before > 0 and window >= LEAST_H and pairs < TAKEN and FromWhole(i, n, flags, before, stayed, new) then
      pairs = pairs + 1
      sold, hours = sold + likely, hours + window
      if taken then
        taken[pairs] = i
      end
    end
    if turns >= TAKEN and pairs >= TAKEN then
      break
    end
  end
  local turnOf, trafficOf = nil, nil
  if exposure > 0 then
    turnOf = movedSum / exposure
    turnOf = turnOf < TURN_MOST and turnOf or TURN_MOST
  end
  if pairs > 0 then
    trafficOf = 24 * sold / hours
  end
  return turnOf, trafficOf, hours, pairs
end

function TraderTable.Basis(trader, taken)
  if not traffic[trader] then
    return nil
  end
  local _, _, hours, pairs = OfLines(trader, Traders.Lines(trader), taken)
  return hours, pairs
end

-- Counts the traders of other guilds with a line in the 28 days and in the 72 hours before the hour set, and
-- notes a move of what every item shares.
local function Count(mid, guilds)
  local now = (hour + 1) * 3600
  local in28, in3 = 0, 0
  for t = 1, count do
    if own[t] ~= 1 and newest[t] > now - FLAT_H * 3600 then
      in28 = in28 + 1
      if newest[t] > now - HORIZON_H * 3600 then
        in3 = in3 + 1
      end
    end
  end
  if mid ~= turnMid or guilds ~= ownGuilds or in28 ~= watched or in3 ~= recent then
    turnMid, ownGuilds, watched, recent = mid, guilds, in28, in3
    version = version + 1
    sharedVersion = version
  end
end

local function SetHour(now)
  local h = floor(now / 3600)
  if h ~= hour then
    hour = h
    return true
  end
  return false
end

-- The median of the turnovers the traders have; TURN_MID with none.
local function MidTurn()
  local n = 0
  for t = 1, count do
    if turn[t] then
      n = n + 1
      sorted[n] = turn[t]
    end
  end
  for i = n + 1, #sorted do
    sorted[i] = nil
  end
  if n == 0 then
    return TURN_MID
  end
  sort(sorted)
  if n % 2 == 1 then
    return sorted[(n + 1) / 2]
  end
  return (sorted[n / 2] + sorted[n / 2 + 1]) / 2
end

-- Each trader's district: the first trader of its place text where two or more share the text.
local function Districts(districtOf)
  for text in pairs(byPlace) do
    byPlace[text] = nil
  end
  for t = 1, count do
    local text = Traders.Place(t)
    if text and text ~= "" then
      local first = byPlace[text]
      if first then
        districtOf[t], districtOf[first] = first, first
      else
        byPlace[text] = t
        districtOf[t] = 0
      end
    else
      districtOf[t] = 0
    end
  end
end

-- Each trader's rank: the traders with a traffic at or under its own, as a share of those with one.
local function Ranks(rankOf)
  local ranked = 0
  for t = 1, count do
    if traffic[t] then
      ranked = ranked + 1
    end
  end
  for t = 1, count do
    local at = nil
    if traffic[t] then
      at = 0
      for other = 1, count do
        if traffic[other] and traffic[other] <= traffic[t] then
          at = at + 1
        end
      end
      at = ceil(at / ranked * RANK_STEPS - 1e-9) / RANK_STEPS
    end
    rankOf[t] = at
  end
end

function TraderTable.Make(now)
  made = true
  began = Stands.Began(now)
  if not hour or floor(now / 3600) > hour then
    SetHour(now)
  end
  count = Traders.Count()
  local stamp = version + 1
  local any, guilds = false, 0
  for guildId in pairs(named) do
    if not Traders.Number(guildId) and Sales.Ranges(guildId, ranges) == 0 then
      guilds = guilds + 1
    end
  end
  Districts(newPlace)
  for t = 1, count do
    local guildId = Traders.Guild(t)
    local n = Traders.Lines(t)
    local turnOf, trafficOf = OfLines(t, n)
    local newestAt = n > 0 and Traders.Line(t, 1) or 0
    local isOwn = (named[guildId] or Sales.Ranges(guildId, ranges) > 0) and 1 or 0
    guilds = guilds + isOwn
    if turnOf ~= turn[t] or trafficOf ~= traffic[t] or newestAt ~= newest[t] or n ~= lines[t] or isOwn ~= own[t]
        or newPlace[t] ~= place[t] then
      turn[t], traffic[t], newest[t], lines[t], own[t], place[t] = turnOf, trafficOf, newestAt, n, isOwn, newPlace[t]
      watchHour[t] = nil
      moved[t], any = stamp, true
    end
  end
  Ranks(newRank)
  for t = 1, count do
    if newRank[t] ~= rank[t] then
      rank[t] = newRank[t]
      moved[t], any = stamp, true
    end
  end
  if any then
    version = stamp
  end
  Count(MidTurn(), guilds > 1 and guilds or 1)
end

function TraderTable.At(now)
  if not made or Stands.Began(now) ~= began then
    TraderTable.Make(now)
  end
  if SetHour(now) then
    Count(turnMid, ownGuilds)
  end
end

function TraderTable.Watch(trader)
  if watchHour[trader] == hour or not hour then
    return
  end
  watchHour[trader] = hour
  local now = (hour + 1) * 3600
  local in3, in28 = 0, 0
  for i = 1, lines[trader] or 0 do
    local at, window, before, stayed, _, _, new, flags = Traders.Line(trader, i)
    local from = (now - at) / 3600
    from = from > 0 and from or 0
    if from >= FLAT_H then
      break
    end
    local share = Share(flags, before, stayed, new)
    local to = from + window
    in28 = in28 + ((to < FLAT_H and to or FLAT_H) - from) * share
    if from < HORIZON_H then
      to = to < HORIZON_H and to or HORIZON_H
      in3 = in3 + TAU_H * (exp(-from / TAU_H) - exp(-to / TAU_H)) * share
    end
  end
  watch3[trader], watch28[trader] = in3, in28
end

-- The busy line: the lowest traffic of the busiest third of the traders that have one, worked out again when the
-- table moved; nil with fewer than BUSY_FROM such traders.
local BUSY_FROM = 3
local busyLine, busyVersion, busyFigures = nil, -1, {}

function TraderTable.Busy(trader)
  if busyVersion ~= version then
    busyVersion = version
    local n = 0
    for t = 1, count do
      if traffic[t] then
        n = n + 1
        busyFigures[n] = traffic[t]
      end
    end
    for i = n + 1, #busyFigures do
      busyFigures[i] = nil
    end
    sort(busyFigures)
    busyLine = n >= BUSY_FROM and busyFigures[n - ceil(n / 3) + 1] or nil
  end
  local mine = traffic[trader]
  return busyLine ~= nil and mine ~= nil and mine >= busyLine
end

-- A world opened: nothing of the last one stands.
Saved.Part("traderTable", function()
  return true
end, function()
  for t = 1, count do
    rank[t], turn[t], place[t], watch3[t], watch28[t], own[t] = nil, nil, nil, nil, nil, nil
    traffic[t], newest[t], lines[t], moved[t], watchHour[t] = nil, nil, nil, nil, nil
  end
  count, made, hour, began = 0, false, nil, nil
  turnMid, watched, recent, ownGuilds = TURN_MID, 0, 0, 1
  version = version + 1
  sharedVersion = version
end)

Signal.On("read ended", function(guildId, whole)
  if whole then
    local trader = Traders.Number(guildId)
    TraderTable.Make(trader and (Traders.Info(trader)) or 0)
  end
end)

Reads.Default(TraderTable.Rank, TraderTable.Near)

GM.TraderTable = TraderTable
