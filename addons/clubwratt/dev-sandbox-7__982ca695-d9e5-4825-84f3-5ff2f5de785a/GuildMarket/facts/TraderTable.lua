-- TraderTable: what every item's figures share about the traders, derived from each trader's whole reads' lines,
-- its open window (facts/TraderOpen: what scans stopped early found gone since its last whole read) and where it
-- stands. It is made anew whenever "read ended" says a whole read landed or a scan stopped early proved its range,
-- and holds arrays by trader number, so a rule reads a trader's figure with one index and nothing is made a call.
--
--   TraderTable.Rank(trader) -> 0 to 1   where the trader's estimate ranks among every trader with one, of any
--                                        source (one population): the share of them it is at or above, in
--                                        twentieths (the busiest 1); 0.5 with no estimate (never read whole, and
--                                        no stopped scan found anything gone there)
--   TraderTable.Reach(trader) -> 0 to 1  its traffic itself as a share of a busy trader's (below), 1 at one: how many of the
--                                        market's shoppers see what is asked there. 0.5 with no estimate. As little as a
--                                        fifth of that where its guild may hold no trader this week (below)
--   TraderTable.Placed(trader) -> true or false   whether its guild's place this week is known (Stands)
--   TraderTable.Placeless(trader) -> true or false   whether its guild more likely holds no trader this week than one: its place
--                                        is not known, its trader was not read since the weekly change, and enough of
--                                        the week is told (its chance of one, below, is under a half)
--   TraderTable.Near(traderA, traderB)   true where the two stand in the same place, so a shopper at one sees
--                                        the other's prices
--   TraderTable.Traffic(trader)          its traffic: listings likely sold a day, over its newest whole reads
--                                        compared and its open window (below); nothing with no figure (every
--                                        traffic is an estimate from goings; a guild's real rate is GuildSales')
--   TraderTable.Source(trader)           where its figure came from: MEASURED (its whole reads' lines, the
--                                        open window folded in where it raises them), ATLEAST (the open window
--                                        alone: what scans stopped early found, one for one), GUESSED (its town's
--                                        measured traffic a listing x its own listings), RANKED (its listings x
--                                        every town's: for its rank alone, no traffic shown); nothing with none
--   TraderTable.Basis(trader, taken) -> hours, pairs   what its measured traffic rests on: the hours of the
--                                        comparisons taken and how many; nothing where it is not measured. Worked out at the
--                                        call from the same lines, so nothing is held for it. Given a table
--                                        `taken`, puts in taken[1..pairs] the numbers of those lines (Traders.Line)
--   TraderTable.Town(trader) -> median, entries   its town's measured traffic a listing and how many entries it
--                                        rests on, where it stands somewhere known this week; nothing where none
--   TraderTable.Other(trader)            where a guess and an at-least figure both stood for a trader with no
--                                        line of its own, the one that lost (unscaled): the at-least figure under
--                                        a guess shown, or the guess under an at-least figure shown; else nothing
--   TraderTable.Kept(trader)             true where its guild stood this week where it stood last week
--   TraderTable.Since(trader) -> seconds  from when its lines are taken (below: the stall its guild stands at);
--                                        nothing where every line is (no week known)
--   TraderTable.Span(trader, from, to, mid) -> sold, hours   what its lines of a span say, by the traffic's own
--                                        lines and rule: the listings likely sold and the hours watched over the
--                                        newest lines whose read before began at or after `from` (with `mid`: whose
--                                        longer part lies at or after it; `from` nothing: every line) and whose
--                                        longer part lies before `to`; nothing where no line is taken. Of the span
--                                        from Since on (`to` math.huge), 24 x sold / hours is its lines' traffic.
--                                        A line it takes brings the table's next making forward to the hour that
--                                        line turns 28 days old, as a line of the traffic's does
--   TraderTable.FLAT_H                   the hours back from a making that a line is taken from: 28 days
--   TraderTable.Raised(trader)           true where its measured traffic was raised by its open window
--   TraderTable.Compares(trader, i)      true where the trader's line i compares its whole read with the whole
--                                        read before it (below), so what went between them went from the store
--   TraderTable.DistrictAt(trader, time) -> district   the district (as traderPlace numbers them) the trader's
--                                        guild stood in during the trader week `time` falls in: this week's where
--                                        `time` is of this week, or that week's place is not known, or it lies more
--                                        than FAR weeks back. A going asks it at the middle of its window, so one
--                                        astride a change takes the district of its longer part
--   TraderTable.WeekAt(time) -> k, from, to   the trader week `time` falls in: 0 for this one (from its begin, or
--                                        always where none is known), k for the k-th before it; and when that
--                                        week began and ended (DistrictAt answers alike for any time in it)
--   TraderTable.Sold(trader) -> figure, scale   what it sells a day as the Scans show it: its traffic, times its
--                                        district's scale where it has one (below); `scale` nil where it was not
--                                        scaled. An estimate either way; nothing with no traffic
--   TraderTable.Busy(trader) -> true or false   whether it is in the upper group of the natural break of what
--                                        the traders whose figure scans saw (MEASURED or ATLEAST) sell a day: at
--                                        or above the busy line; false for any other, and for every trader where
--                                        no line stands (facts/TraderScale says how, and when)
--   TraderTable.BusyLine() -> line, busy, voters, settled   that line, what a trader sells a day to be busy
--                                        (nothing where none stands), how many are busy, how many vote, and
--                                        whether the figures are settled (false from a UI load's first making
--                                        until the guilds' sales are walked: the line is of unscaled figures then)
--   TraderTable.BUSY_FROM                the voters a line needs
--   TraderTable.Known(fn, whole)         hands in fn(guildId, from, to) -> the guild's sales in those seconds, his
--                                        own left out, or nothing where its history kept does not hold them all,
--                                        and whole() -> true where the sums fn reads are made for the facts open:
--                                        the engine's (GuildSales), a layer above, hands them in as it loads
--   TraderTable.Rescale()                works the districts' scales out anew from the figures held and Known: as
--                                        Make ends, and as the guilds' sales Known reads were made anew; where
--                                        those moved the cut of a guild he has left (Newest), or a guild was
--                                        named his or another's since, it makes the table anew instead
--   TraderTable.Arrays() -> rank, turn, place, watch3, watch28, own, reach
--                                        the arrays by trader number that Evidence's `In` names traderRank,
--                                        traderTurn, traderPlace, traderWatch3, traderWatch28, traderOwn and
--                                        traderReach. They stay the same seven tables for good. rank, turn and
--                                        reach hold nil for a trader with no figure (reach a number where its guild
--                                        may hold no trader); the two watch arrays are good for a trader once
--                                        TraderTable.Watch(trader) was called at the hour set
--   TraderTable.Shared() -> turnMid, watched, recent, ownGuilds
--                                        what Evidence's `In` names so: the median trader's turnover a day (0.08
--                                        with none), the traders of other guilds with a watch figure, those of
--                                        them watched in the last 72 hours, the player's guilds (1 at the least)
--   TraderTable.At(now)                  sets the hour the clock figures are for (the hours under watch, `watched`
--                                        and `recent`): the hour `now` falls in, read at its end. Makes the table
--                                        where a world was opened since, or where the trader week of `now` began
--                                        at another time than the one the table was made for (Stands.Began)
--   TraderTable.Stale()                  where the traders stand was noted anew (capture's stands job, as it
--                                        ends): the next At makes the table, so a guild that kept its place
--                                        across a weekly change has its figures again without a scan
--   TraderTable.Watch(trader)            works out that trader's hours under watch for the hour set, where they
--                                        are of another hour
--   TraderTable.Open(trader) -> from, at, since, lines3, lines28   its open window apart from its lines, for the
--                                        hour set: when the window opened and its newest count's time (nil where
--                                        none), the deepest cover of its stopped scans (TraderOpen.Of: 0 none), and
--                                        the watch hours of its lines alone (72 hours weighed, 28 days); watch3 and
--                                        watch28 add the window's hours x its share to these. For a reader that
--                                        weighs the window by something other than the store's share. For a
--                                        guild he has left, the window from its cut, and none wholly before it
--   TraderTable.Make(now)                makes every figure anew from the facts; moves the hour on where `now`
--                                        is past it. A whole read's end, and a range's (a scan stopped early that
--                                        proved its range), do this with the read's time, so the goings it wrote
--                                        and the watch hours that found them move in one step
--   TraderTable.Own(guildId, own)        the caller that knows the player's guilds names each (not saved: said
--                                        again each session): a guild is his where it is named his now. Until
--                                        any is named this session, a trader's guild whose sales history was
--                                        read is his without being named, so his guilds are not another's for
--                                        a moment at a UI load
--   TraderTable.Newest(fn)               hands in fn(guildId) -> the time of the guild's newest sale kept (0
--                                        where none), or nothing while the guilds' sums are not made: the
--                                        engine's (GuildSales), a layer above, hands it in as it loads
--   TraderTable.Cut(trader) -> time      for a trader of a guild he has left (its history read, no longer named
--                                        his): its newest sale read, the cut (0: none kept). Before it the
--                                        guild's history speaks for what sold there and its goings weigh
--                                        nothing; after it the trader is another's, and its watch hours count
--                                        only the hours after it (A6), so goings found after the cut divide by
--                                        hours after it. Nothing for any other trader, and for one he has left
--                                        while the cut is not known (the guilds' sums not made): it is his
--                                        until then
--   TraderTable.SalesRead(now)           a burst of sales read from his guilds' histories ended (capture's
--                                        history pass of a guild): where any took a listing out of a trader's
--                                        tally since the making (Reads, as each sale is added), the table is made
--                                        at `now`, so the tally and the figure, watch hours and items that read
--                                        it move in one step, once a burst
--   TraderTable.Version()                rises whenever any figure of the table moved
--   TraderTable.His(trader) -> 1, 0 or nothing   whether the trader is one of his own guilds', once that is settled in this
--                                        UI load: nothing until his guilds were named, and for a guild he has left
--                                        while its cut is not known (it stands as his until then)
--
-- How each figure is made (the old add-on's two traffic figures, rule digest 2.5, without their clock):
--   A line compares a whole read with the read before it. It compares two whole reads (Compares) where its flags
--   lack OLD_PARTIAL or hold SPLIT (a whole read stood before it, and its watch share is then whole too); or where they have it and an older line is kept, since lines are written only at whole reads,
--   so a whole read stood before it and partial reads between only added listings, proving nothing gone; or, for
--   the oldest line kept with the flag, where the listings known before held COVER of those the whole read found.
--   That oldest line is a trader's first whole read after stopped ones (it compares the stopped reads' few pages:
--   Harbingers of Light, 300 of 5520) or its second with stopped ones between, and the saved line does not say
--   which: a store's own size moves by a few hundredths over hours, a stopped read's pages are a part of it
--   Every line taken is of the 28 days before the making (FLAT_H), and the table is made anew as the oldest line
--   taken turns 28 days old.
--   guess     for a trader with no line taken and a full scan's listing count: the median, over its town's entries,
--             of measured traffic a listing (TraderGuess), times its own listings; the larger of that and its
--             open window's figure (GUESSED or ATLEAST). Its town is its district where Stands knows where it stands
--             this week (else none: Smart Trader silent, or absent). The entries: each measured trader's lines'
--             figure over its listings for its district this week, and each trader's lines of the weeks before
--             `since` (a line astride it by its longer part) for the place it stood in then (Stands.Weeks), so a
--             mover speaks for its old town and its
--             new town's figure is never its own old lines nor the stall's last occupant's (settled with James).
--             With no entry for its town (or standing alone), its listings x the median of every entry: RANKED,
--             for its rank only (a town never measured is guessed four times off one time in ten)
--   turn      over the newest five lines that compare two whole reads with no partial read between them (flags
--             without OLD_PARTIAL), or with partial reads between whose listings put up since were counted new
--             (SPLIT: facts/Reads), and had listings: (went + new) / 2 over (before x window hours / 24), held at
--             0.3 a day. A partial read's finds were not watched the whole window, so they would swell `before`.
--             With none of its own: the median of its town's measured turnovers, held to steps of x1.5 (Stepped); else none (the median of all
--             measured turnovers, turnMid, stands for it)
--   traffic   over the newest five lines that compare two whole reads (Compares), had listings and span LEAST_H
--             hours or more: 24 x likely sold / their window hours. Partial reads between count: what they added
--             and went before the whole read went in the window. A line's window is its hours rounded up, so one
--             of 1 can be minutes (Harbingers of Light's, 4 minutes); from LEAST_H (3, a watch of more than 2
--             hours) the rounding puts the rate under by a third at the most, less as the watch grows. Nothing
--             sold over such lines is a true zero. No correction is made for the sales never seen (a listing put
--             up and sold between two reads): the one estimate the console's log sets against a guild's own
--             rate from a pair of whole reads (hours inferred) read over that rate, not under
--   open      the open window (TraderOpen): its likely over its hours, held at LEAST_H at the least. Beside the
--             lines it is one more window, 24 x (likely + its likely) / (hours + its hours), taken only where its
--             own rate is above the lines' (then, and only then, the pooled figure is higher: a stopped scan never
--             lowers a measured figure); with no line taken it is the traffic (ATLEAST) where it found any gone.
--             It speaks for the stall only where it opened at or after `since` (below), as a line does. It is the
--             line the next whole read writes, unfinished: that line holds its count and the window is let go
--   Both, and so the rank, the busy line and every figure made from them, take only the lines of the stall the
--   guild stands at: a line whose read before it began (its time less its window) at or after the beginning of
--   the first of the weeks, up to this one, the guild has stood where it stands this week (Stands.Weeks, the
--   place's words compared). Each week the guilds bid for the stalls, so a line of a guild that moved, or whose
--   place this week or last is not known, may speak of another stall: its lines of before this week's beginning
--   (Stands.Began) are kept (Traders) and not used here (James: "We want to keep all the data but not use it in
--   the places where we don't know if it applies"). A guild that kept its place keeps its lines across the
--   change (James: "Guilds that stayed in the same district should keep their numbers"). With no week ever noted
--   (no Smart Trader) no change is known, and every line is taken
--   rank      the traders with an estimate at or under its own, as a share of those with one, rounded up
--             to a twentieth: a trader that passes another, or a new trader among them, then moves the rank of
--             the few that cross a twentieth and not of every trader between
--   reach     its estimate over the busy trader's, 1 at the most, rounded up to a twentieth (0.05 at the least: an ask
--             counts for something wherever it stands). The busy trader is the one at which half of all the market's
--             traffic has been passed, counted from the busiest down: where the shopper in the middle shops. So quiet
--             traders scanned, however many, hardly move it, where they would lift every rank.
--             A guild whose place this week is not known and whose trader was not read since the weekly change may
--             have won no stall, and then nobody can buy what it lists: its reach is that x the chance that it holds one,
--             1 - (1 - HELD) x how much of the week is told: the traders placed this week over those placed last week (over
--             all, where none was), 1 at the most. So with no place told yet (Smart Trader absent, or its week not noted)
--             no reach is lowered, with a few places told hardly any, and by HELD once as many are known as the week before
--   district  the number of the first trader whose place text is the same, where two or more share it; else 0
--   scale     Sold, the votes and the busy line: facts/TraderScale says how
--   watch3    over its lines, the hours of [at - window, at] inside the last 72, x share, each hour weighed
--             e^(-hours ago / 48); share is 1, or min(1, before / (stayed + new)) on a line with a partial read
--             before it; and its open window's hours x the most of the store one of its stopped scans showed
--   watch28   the same hours inside the last 28 days, unweighed. For a guild he has left, both count only the
--             hours after its cut (TraderTable.Cut), lines and open window alike: before it the guild's history
--             speaks and its goings weigh nothing, so hours from before it would divide goings from after it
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
local TraderOpen = GM.TraderOpen
local TraderGuess = GM.TraderGuess
local TraderScale = GM.TraderScale

local TraderTable = {}

-- Where a trader's figure came from (TraderTable.Source), best first: its full scans' lines; what scans stopped
-- early found gone since its last full scan, one for one (at least that); a guess from its town and its size; its
-- size alone, for its rank and never shown. Nothing: no figure.
TraderTable.MEASURED, TraderTable.ATLEAST, TraderTable.GUESSED, TraderTable.RANKED = 1, 2, 3, 4   -- (TraderOpen's too)
local MEASURED, GUESSED, RANKED = TraderTable.MEASURED, TraderTable.GUESSED, TraderTable.RANKED

local TAKEN = 5               -- the newest lines a turnover or a traffic is made from
local TURN_MOST = 0.3         -- a turnover is held at this a day
local TURN_MID = 0.08         -- the median turnover where no trader has one
local LEAST_H = 3             -- a line's window, in hours rounded up, that a traffic takes: a watch of over 2 hours
local COVER = 0.9             -- the share of the store the oldest flagged line must have known to compare whole reads
local TAU_H, HORIZON_H, FLAT_H = 48, 72, 28 * 24
TraderTable.FLAT_H = FLAT_H
local UNKNOWN_RANK = 0.5
-- The chance that a guild with no known place holds a trader all the same, a rough figure. In three weeks of the owner's log
-- (to 2026-12-26) he opened 226 traders, each once a week, and 4 stood at no place known, 2 of 36 in the newest week; of 213
-- traders kept 29 to 45 had no place. So between a fourteenth and a fifth of those did hold a stall. The upper end, since
-- he mostly walks to traders whose place is shown.
local HELD = 0.2
local TURN_STEP = math.log(1.5)   -- a town's turnover, taken by a trader with none of its own, is held to steps of
                                  -- x1.5 (below)
local RANK_STEPS = 20         -- a rank and a reach are whole numbers of these parts
local OLD_PARTIAL, SPLIT = Traders.OLD_PARTIAL, Traders.SPLIT
local WEEK_S = 7 * 86400
local FAR = 5                -- the weeks before this one a going's district is looked up in: goings count 28 days
                             -- back, and the middle of a window astride that reaches into a fifth week

local floor, ceil, exp, sort, sub = math.floor, math.ceil, math.exp, table.sort, string.sub

local rank, turn, place, watch3, watch28, own, reach = {}, {}, {}, {}, {}, {}, {}
local traffic, newest, lines, watchHour = {}, {}, {}, {}
local source, measured = {}, {}       -- by trader: where its traffic came from; its lines' figure alone (Rescale)
local openFrom, openAt, openShare = {}, {}, {}  -- by trader: its open window (TraderOpen), for its watch hours
local lines3, lines28 = {}, {}        -- by trader: its watch hours of its lines alone (TraderTable.Open)
local estimate = {}                   -- by trader: the figure it is ranked by (its traffic, or its size's guess)
local other = {}                      -- by trader: of a guess and an at-least figure, the one that lost (Other)
local ownTurn, newTraffic, newSource = {}, {}, {}   -- scratch, by trader: a making's first pass
local prevFrom, prevTown = {}, {}     -- scratch, by trader: from when its lines speak for the place it stood in
                                      -- the week before `since`, and that place's district this week
local placed = {}                     -- scratch, by trader: its place this week is known (Stands): its town
local placedBefore = {}               -- scratch, by trader: its place last week is known
local placeless = {}                  -- by trader: true where its guild likely holds no trader this week
local ranks = {}                      -- scratch: the estimates, sorted
local perListing, turns = TraderGuess.New(), TraderGuess.New()  -- the towns' measured traffic a listing; turnovers
local madeAt, soonest = 0, math.huge  -- the making's time; when its oldest line taken turns 28 days old
local named = {}              -- guild id -> true for a guild the caller named as the player's
local told = false            -- whether the caller named any guild this session (TraderTable.Own)
local cutAt = {}              -- by trader: the cut of a guild he has left (TraderTable.Cut); nil for any other
local newestOf = nil          -- TraderTable.Newest's function
local tallied = false         -- a sale read moved a trader's tally since the making (TraderTable.SalesRead)
local count = 0               -- traders the arrays hold
local turnMid, watched, recent, ownGuilds = TURN_MID, 0, 0, 1
local version = 0
local hour = nil              -- the hour the clock figures are for
local made = false
local began = nil             -- when the trader week the figures are of began (Stands.Began); nil: none known
local byPlace, ranges = {}, {}
local newPlace, newRank, newReach = {}, {}, {}
local since = {}                      -- by trader: from when its lines are taken; nil: every line (no week known)
local past = {}                       -- (trader - 1) x FAR + k: its district k weeks before this one; -1 not known
local weeks = {}                      -- scratch: Stands.Weeks
local kinds, shifted = {}, {}         -- scratch, by trader: Stood's kind, and whether its weeks moved

function TraderTable.Rank(trader)
  return rank[trader] or UNKNOWN_RANK
end

function TraderTable.Reach(trader)
  return reach[trader] or UNKNOWN_RANK
end

function TraderTable.Placed(trader)
  return placed[trader] == true
end

function TraderTable.Placeless(trader)
  return placeless[trader] == true
end

function TraderTable.Near(traderA, traderB)
  local district = place[traderA]
  return district ~= nil and district ~= 0 and district == place[traderB]
end

function TraderTable.Traffic(trader)
  return traffic[trader]
end

TraderTable.Sold, TraderTable.Busy, TraderTable.Known = TraderScale.Sold, TraderScale.Busy, TraderScale.Known
TraderTable.BusyLine, TraderTable.BUSY_FROM = TraderScale.Line, TraderScale.BUSY_FROM

function TraderTable.Source(trader)
  return source[trader]
end

function TraderTable.DistrictAt(trader, time)
  if not began or time >= began then
    return place[trader] or 0
  end
  local k = ceil((began - time) / WEEK_S)
  local district = k <= FAR and past[(trader - 1) * FAR + k] or -1
  return district >= 0 and district or (place[trader] or 0)
end

function TraderTable.WeekAt(time)
  if not began or time >= began then
    return 0, began or -math.huge, math.huge
  end
  local k = ceil((began - time) / WEEK_S)
  return k, began - k * WEEK_S, began - (k - 1) * WEEK_S
end

function TraderTable.Arrays()
  return rank, turn, place, watch3, watch28, own, reach
end

function TraderTable.Shared()
  return turnMid, watched, recent, ownGuilds
end

function TraderTable.Version()
  return version
end


function TraderTable.Own(guildId, isOwn)
  if (named[guildId] or false) ~= (isOwn and true or false) or not told then
    made = false          -- (own, the cut and the watch hours they shape move at the next making)
  end
  named[guildId], told = isOwn and true or nil, true
end

function TraderTable.Newest(fn)
  newestOf = fn
end

function TraderTable.Cut(trader)
  return cutAt[trader]
end

-- Whether a guild is his (1 or 0), and for one he has left, the cut: named his now; else, with its history read,
-- his until any guild was named this session and its newest sale read is known, then left at that sale.
local function Owned(guildId)
  if named[guildId] then
    return 1, nil
  elseif Sales.Ranges(guildId, ranges) == 0 then
    return 0, nil
  end
  local cut = told and newestOf and newestOf(guildId)
  if not cut then
    return 1, nil
  end
  return 0, cut
end

function TraderTable.His(trader)
  local guildId = Traders.Guild(trader)
  if not told or own[trader] == 1 and not named[guildId] and not select(2, Owned(guildId)) then
    return nil
  end
  return own[trader]
end

-- The share of a line's window under watch: all of it, or what the known listings were of those it showed where
-- a partial read stood before it.
local function Share(flags, before, stayed, new)
  if flags % 2 >= OLD_PARTIAL and flags % 4 < SPLIT and stayed + new > 0 and before < stayed + new then
    return before / (stayed + new)
  end
  return 1
end

-- Whether line i of a trader's n compares its whole read with a whole read before it (the header says how).
local function FromWhole(i, n, flags, before, stayed, new)
  return flags % 2 < OLD_PARTIAL or flags % 4 >= SPLIT or i < n or before >= COVER * (stayed + new)
end

function TraderTable.Compares(trader, i)
  local n = Traders.Lines(trader)
  if i < 1 or i > n then
    return false
  end
  local _, _, before, stayed, _, _, new, flags = Traders.Line(trader, i)
  return FromWhole(i, n, flags, before, stayed, new)
end

-- A trader's turnover and traffic from its newest lines of the stall its guild stands at (since: the header says
-- which), or, given `to`, from its lines from `from` whose longer part lies before `to` (a going's district is taken
-- so too: DistrictAt; with `mid`, `from` too is held against a line's longer part, so a span that ends where
-- another begins leaves a line astride them to one of the two); never a line more than 28 days older than the
-- making (FLAT_H). Also the hours and lines the traffic rests on; nil for a figure it has no such line for.
-- A line's window is whole hours rounded up, so its time less its window is at or before the read before it.
local function OfLines(trader, n, taken, from, to, mid)
  local movedSum, exposure, turnsTaken = 0, 0, 0
  local sold, hours, pairs = 0, 0, 0
  from = to and from or since[trader]
  local oldest = madeAt - FLAT_H * 3600
  for i = 1, n do
    local at, window, before, stayed, went, _, new, flags, likely = Traders.Line(trader, i)
    if from and at - window * (mid and 1800 or 3600) < from or at < oldest then
      break
    end
    local inside = not to or at - window * 1800 < to   -- (given `to`: the longer part before it, as DistrictAt)
    if inside and before > 0 and (flags % 2 < OLD_PARTIAL or flags % 4 >= SPLIT) and turnsTaken < TAKEN then
      turnsTaken = turnsTaken + 1
      movedSum, exposure = movedSum + (went + new) / 2, exposure + before * window / 24
      soonest = at + FLAT_H * 3600 < soonest and at + FLAT_H * 3600 or soonest
    end
    if inside and before > 0 and window >= LEAST_H and pairs < TAKEN and FromWhole(i, n, flags, before, stayed, new) then
      pairs = pairs + 1
      sold, hours = sold + likely, hours + window
      soonest = at + FLAT_H * 3600 < soonest and at + FLAT_H * 3600 or soonest
      if taken then
        taken[pairs] = i
      end
    end
    if turnsTaken >= TAKEN and pairs >= TAKEN then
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
  return turnOf, trafficOf, hours, pairs, sold
end

function TraderTable.Basis(trader, taken)
  if source[trader] ~= MEASURED then
    return nil
  end
  local _, _, hours, pairs = OfLines(trader, Traders.Lines(trader), taken)
  return hours, pairs
end

function TraderTable.Since(trader)
  return since[trader]
end

function TraderTable.Span(trader, from, to, mid)
  local _, _, hours, pairs, sold = OfLines(trader, Traders.Lines(trader), nil, from, to, mid)
  if pairs == 0 then
    return nil
  end
  return sold, hours
end

function TraderTable.Raised(trader)
  return source[trader] == MEASURED and traffic[trader] ~= measured[trader]
end

function TraderTable.Town(trader)
  if not placed[trader] then
    return nil
  end
  return TraderGuess.Town(perListing, place[trader])
end

function TraderTable.Other(trader)
  return other[trader]
end

function TraderTable.Kept(trader)
  return kinds[trader] == 1
end

-- Whether a guild he has left has another cut than the making took (a walk of the guilds' sums made it known or
-- moved it), or a guild became his or another's since.
local function CutMoved()
  for t = 1, count do
    local isOwn, cut = Owned((Traders.Guild(t)))
    if isOwn ~= own[t] or cut ~= cutAt[t] then
      return true
    end
  end
  return false
end

-- (Where a cut moved, the table is made anew at the last making's time, so own, the watch hours and every item
-- that reads them move in the step that moved the cut; that making ends here again, the cut then the same.)
function TraderTable.Rescale()
  if made and newestOf and CutMoved() then
    TraderTable.Make(madeAt)
    return
  end
  TraderScale.Make(count)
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

-- The estimate of the busy trader (the header's reach) among ranks[1..ranked], sorted; nil with none.
local function BusyAt(ranked)
  local whole, run, at = 0, 0, ranked
  for i = 1, ranked do
    whole = whole + ranks[i]
  end
  while at > 1 and run + ranks[at] < whole / 2 do
    run, at = run + ranks[at], at - 1
  end
  return ranks[at]
end

-- Each trader's rank: the traders with an estimate of any kind at or under its own, as a share of those with one:
-- one population, the measured, the at-least, the guessed and those ranked by their size alone, so the median of
-- the market ranks 0.5. And each one's reach, of the same estimates.
local function Ranks(rankOf, reachOf)
  local ranked, here, before = 0, 0, 0
  for t = 1, count do
    here, before = here + (placed[t] and 1 or 0), before + (placedBefore[t] and 1 or 0)
    if estimate[t] then
      ranked = ranked + 1
      ranks[ranked] = estimate[t]
    end
  end
  for i = ranked + 1, #ranks do
    ranks[i] = nil
  end
  sort(ranks)
  local busy = BusyAt(ranked)
  local told = count > 0 and here / (before > 0 and before or count) or 0
  local held = 1 - (1 - HELD) * (told < 1 and told or 1)
  for t = 1, count do
    local at, e = nil, estimate[t]
    local mayHoldNone = here > 0 and not placed[t] and select(2, Traders.Info(t)) < began
    reachOf[t] = mayHoldNone and UNKNOWN_RANK * held or nil
    placeless[t] = mayHoldNone and held < 0.5 or nil
    if e then
      local low, high = 1, ranked            -- the last place holding an estimate at or under e: how many are
      while low < high do
        local mid = ceil((low + high) / 2)
        if ranks[mid] <= e then
          low = mid
        else
          high = mid - 1
        end
      end
      at = ceil(low / ranked * RANK_STEPS - 1e-9) / RANK_STEPS
      local steps = e < busy and ceil(e / busy * RANK_STEPS - 1e-9) or RANK_STEPS
      reachOf[t] = (steps > 1 and steps or 1) / RANK_STEPS * (mayHoldNone and held or 1)
    end
    rankOf[t] = at
  end
end


-- Where trader t's guild stood in the weeks before this one, from `out` (Stands.Weeks' form; nil: no stand kept, or
-- no week known): since[t], from when its lines are taken (the beginning of the first of the weeks, up to this one,
-- it stood where it stands this week), and its district in each of the FAR weeks before (this week's numbers:
-- Districts ran first). shifted[t] true where either moved; kinds[t]: 1 kept its place (Kept)
-- it, 2 moved, 3 its place this week or last not known.
local function DistrictOf(words)
  local first = byPlace[#words > 60 and sub(words, 1, 60) or words]     -- (Traders.SetPlace cuts at 60 bytes)
  return first and newPlace[first] or 0
end

local function Stood(t, out)
  local from, kind, stayed = nil, 3, 0
  if began then
    local here = out and out[1]
    while here and out[stayed + 2] == here do
      stayed = stayed + 1
    end
    from = began - stayed * WEEK_S
    kind = (not here or not out[2]) and 3 or stayed > 0 and 1 or 2
  end
  local moves = since[t] ~= from
  since[t] = from
  for k = 1, FAR do
    local words, district = out and out[k + 1], -1
    if words then
      district = DistrictOf(words)
    end
    local at = (t - 1) * FAR + k
    moves = moves or past[at] ~= district
    past[at] = district
  end
  -- The place before `since` and the weeks it stood there: its lines of those weeks speak for that place.
  local was, more = from and out and out[stayed + 2], 0
  while was and out[stayed + 3 + more] == was do
    more = more + 1
  end
  prevFrom[t], prevTown[t] = was and from - (more + 1) * WEEK_S or nil, was and DistrictOf(was) or nil
  kinds[t], shifted[t], placed[t] = kind, moves, out and out[1] and true or nil
  placedBefore[t] = out and out[2] and true or nil
end

-- Stands.Weeks' call for one guild: its trader's weeks, where it has one.
local function StoodOf(guildId)
  local t = Traders.Number(guildId)
  if t and t <= count then
    Stood(t, weeks)
  end
end

-- Every trader's weeks: those of a guild with a stand kept in one walk of the stands, the others with none.
local function AllStood(now)
  for t = 1, count do
    kinds[t] = nil
  end
  if began then
    Stands.Weeks(now, weeks, StoodOf)
  end
  for t = 1, count do
    if not kinds[t] then
      Stood(t, nil)
    end
  end
end

-- A making's first pass over one trader: what it has of its own (its lines, its open window, its own flag, its
-- place), and its entries for its town's guesses and turnovers: its lines of this stall for its town this week, its
-- lines of the weeks before `since` for the place it stood in then. Returns whether a figure moved, and its own flag.
local function OwnFigures(t)
  local guildId = Traders.Guild(t)
  local n = Traders.Lines(t)
  local turnOf, lineOf, hours, _, likely = OfLines(t, n)
  local trafficOf, src, oFrom, oAt, oShare = TraderOpen.Figure(t, lineOf, hours, likely, since[t])
  local newestAt = n > 0 and Traders.Line(t, 1) or 0
  local isOwn, cut = Owned(guildId)
  local whole, _, listings = Traders.Info(t)
  ownTurn[t], newTraffic[t], newSource[t] = turnOf, trafficOf, src
  local town = placed[t] and newPlace[t] or 0      -- (where it stands this week is not known: every town's only)
  if turnOf then
    TraderGuess.Add(turns, town, turnOf)
  end
  if whole > 0 and listings > 0 and lineOf then
    TraderGuess.Add(perListing, town, lineOf / listings)
  end
  if whole > 0 and listings > 0 and prevFrom[t] then
    local _, oldOf = OfLines(t, n, nil, prevFrom[t], since[t])
    if oldOf then
      TraderGuess.Add(perListing, prevTown[t], oldOf / listings)
    end
  end
  local moves = lineOf ~= measured[t]
  measured[t] = lineOf
  -- What an item's figures read of the trader beside its rank and turnover (below): its district, own flag, and the
  -- lines and open window its watch hours are worked out from. No item reads the watch hours of his own trader (its
  -- sales are known: engine/rule/Pace), so a sale his guild's history tells moves its window and no figure.
  local moved = newestAt ~= newest[t] or n ~= lines[t] or isOwn ~= own[t] or newPlace[t] ~= place[t] or shifted[t]
    or cut ~= cutAt[t]
  if moved or oFrom ~= openFrom[t] or oAt ~= openAt[t] or oShare ~= openShare[t] then
    newest[t], lines[t], own[t], place[t], cutAt[t] = newestAt, n, isOwn, newPlace[t], cut
    openFrom[t], openAt[t], openShare[t] = oFrom, oAt, oShare
    watchHour[t] = nil
    moves = moves or moved or isOwn ~= 1
  end
  return moves, isOwn
end

-- A town's median turnover as a trader with none of its own takes it: held to the nearest step of TURN_STEP (as a
-- rank is held to twentieths), so a full scan of a measured trader there, which moves the median a little, moves
-- no step and no price; nothing where none.
local function Stepped(mid)
  return mid and mid > 0 and exp(floor(math.log(mid) / TURN_STEP + 0.5) * TURN_STEP) or mid
end

-- A making's second pass over one trader, once its town's medians are made: where no line of its own is taken, its
-- town's measured traffic a listing times its own listings (a full scan's count) where its town has one, the larger
-- of that and its at-least figure; else its size against every town's, for its rank alone (the larger of that and
-- an at-least figure, which then is what shows). Its
-- turnover where it has none of its own: its town's median, else none (the median of all, turnMid, stands for it).
-- Returns whether a figure moved.
local function Guessed(t)
  local trafficOf, src = newTraffic[t], newSource[t]
  local estimateOf, otherOf = trafficOf, nil
  local whole, _, listings = Traders.Info(t)
  local town = placed[t] and place[t] or 0
  if src ~= MEASURED and whole > 0 and listings > 0 then
    local mid, all = TraderGuess.Town(perListing, town), TraderGuess.All(perListing)
    if mid and mid * listings > (trafficOf or -1) then
      otherOf, trafficOf, src, estimateOf = trafficOf, mid * listings, GUESSED, mid * listings
    elseif mid then
      otherOf = mid * listings                -- (its at-least figure is shown: the guess lost)
    elseif not mid and all then
      -- (an at-least figure is a floor under its size's estimate too: a shallow scan never lowers a rank)
      local size = all * listings
      src, estimateOf = trafficOf and src or RANKED, (trafficOf or 0) > size and trafficOf or size
    end
  end
  local turnOf = ownTurn[t] or Stepped((TraderGuess.Town(turns, town)))
  local moves = trafficOf ~= traffic[t] or src ~= source[t] or estimateOf ~= estimate[t]
  traffic[t], source[t], estimate[t], other[t] = trafficOf, src, estimateOf, otherOf   -- (no item reads them)
  if turnOf ~= turn[t] then
    turn[t], moves = turnOf, true
  end
  return moves
end

function TraderTable.Make(now)
  made, madeAt, soonest, tallied = true, now, math.huge, false
  began = Stands.Began(now)
  if not hour or floor(now / 3600) > hour then
    SetHour(now)
  end
  count = Traders.Count()
  local any, guilds = false, 0
  for guildId in pairs(named) do
    if not Traders.Number(guildId) then         -- (one with a trader is counted with it, below)
      guilds = guilds + 1
    end
  end
  Districts(newPlace)
  AllStood(now)
  TraderGuess.Clear(perListing)
  TraderGuess.Clear(turns)
  for t = 1, count do
    local moves, isOwn = OwnFigures(t)
    any, guilds = any or moves, guilds + isOwn
  end
  TraderGuess.Make(perListing)
  TraderGuess.Make(turns)
  for t = 1, count do
    any = Guessed(t) or any
  end
  Ranks(newRank, newReach)
  for t = 1, count do
    if newRank[t] ~= rank[t] or newReach[t] ~= reach[t] then
      rank[t], reach[t], any = newRank[t], newReach[t], true
    end
  end
  if any then
    version = version + 1
  end
  Count(TraderGuess.All(turns) or TURN_MID, guilds > 1 and guilds or 1)
  TraderScale.Make(count)
end

function TraderTable.Stale()
  made = false
end

function TraderTable.At(now)
  if not made or Stands.Began(now) ~= began or now >= soonest then
    TraderTable.Make(now)
  end
  if SetHour(now) then
    Count(turnMid, ownGuilds)
  end
end

-- The hours of one window ending at `at` and `window` hours long, x share, added to the 72 hours' (each hour
-- weighed by its age) and the 28 days' of the hour ending at `now`; only those after `cut` where one is given.
local function Watched(now, at, window, share, in3, in28, cut)
  local from = (now - at) / 3600
  from = from > 0 and from or 0
  local to = from + window
  local most = cut and cut > 0 and (now - cut) / 3600 or FLAT_H
  most = most < FLAT_H and most or FLAT_H
  to = to < most and to or most
  if from >= FLAT_H or to <= from then
    return in3, in28
  end
  in28 = in28 + (to - from) * share
  if from < HORIZON_H then
    to = to < HORIZON_H and to or HORIZON_H
    in3 = in3 + TAU_H * (exp(-from / TAU_H) - exp(-to / TAU_H)) * share
  end
  return in3, in28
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
    if now - at >= FLAT_H * 3600 then
      break
    end
    in3, in28 = Watched(now, at, window, Share(flags, before, stayed, new), in3, in28, cutAt[trader])
  end
  lines3[trader], lines28[trader] = in3, in28
  if openAt[trader] then
    in3, in28 = Watched(now, openAt[trader], (openAt[trader] - openFrom[trader]) / 3600, openShare[trader], in3, in28,
      cutAt[trader])
  end
  watch3[trader], watch28[trader] = in3, in28
end

function TraderTable.Open(trader)
  TraderTable.Watch(trader)
  local from, at, cut = openFrom[trader], openAt[trader], cutAt[trader]
  if at and cut and at <= cut then
    from, at = nil, nil                       -- (a guild he has left: a window wholly before the cut is none)
  elseif at and cut and from < cut then
    from = cut
  end
  local cover = at and select(5, TraderOpen.Of(trader)) or 0
  return from, at, cover, lines3[trader] or 0, lines28[trader] or 0
end

-- A world opened: nothing of the last one stands.
Saved.Part("traderTable", function()
  return true
end, function()
  for t = 1, count do
    rank[t], reach[t], turn[t], place[t], watch3[t], watch28[t], own[t] = nil, nil, nil, nil, nil, nil, nil
    traffic[t], newest[t], lines[t], watchHour[t] = nil, nil, nil, nil
    since[t], kinds[t], shifted[t] = nil, nil, nil
    source[t], measured[t], openFrom[t], openAt[t], openShare[t] = nil, nil, nil, nil, nil
    lines3[t], lines28[t], cutAt[t] = nil, nil, nil
    estimate[t], ownTurn[t], newTraffic[t], newSource[t], prevFrom[t], prevTown[t] = nil, nil, nil, nil, nil, nil
    other[t] = nil
    placed[t], placedBefore[t], placeless[t] = nil, nil, nil
  end
  for k = 1, #past do
    past[k] = nil
  end
  TraderScale.Reset(count)
  count, made, hour, began, madeAt, soonest = 0, false, nil, nil, 0, math.huge
  turnMid, watched, recent, ownGuilds = TURN_MID, 0, 0, 1
  version = version + 1
end)

-- A sale read from his guild's history that took a listing out moved its trader's tally and span (Reads, which
-- hears it first, as it loaded first): noted, for the burst's end (TraderTable.SalesRead).
Signal.On(Sales.ADDED, function(_, guildId)
  local trader = Traders.Number(guildId)
  if trader and trader <= count and select(5, Traders.Ranged(trader)) ~= openAt[trader] then
    tallied = true
  end
end)

function TraderTable.SalesRead(now)
  if tallied and made then
    TraderTable.Make(now)
  end
end

-- A whole read, or a stopped scan that proved its range (its tally and span moved), makes the table at its time:
-- the goings it wrote and the hours that found them move in one step.
Signal.On("read ended", function(guildId, whole, _, _, _, _, covered)
  if whole or covered then
    local trader = Traders.Number(guildId)
    TraderTable.Make(trader and select(2, Traders.Info(trader)) or 0)
  elseif made and not TraderTable.Placed(Traders.Number(guildId)) then
    TraderTable.Stale()               -- (any read of it says that it holds a trader: its reach)
  end
end)

TraderScale.Bind(place, own, source, traffic, measured, TraderTable.Basis)
Reads.Default(TraderTable.Rank, TraderTable.Near)

GM.TraderTable = TraderTable
