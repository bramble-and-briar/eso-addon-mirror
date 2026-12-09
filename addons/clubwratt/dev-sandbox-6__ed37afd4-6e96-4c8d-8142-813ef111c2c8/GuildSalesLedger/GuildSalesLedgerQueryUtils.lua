-- GuildSalesLedgerQueryUtils.lua: reading the ledger's blocks (pure).
--
-- Every reading is a walk over block text, one block at a time, so the caller can spread it
-- over frames. Two kinds: totals per item (sales, units, gold, lowest and highest price for
-- one, the newest sale), and the best few hundred single sales by some order. Neither builds a
-- table per sale it does not keep, nor a string per sale read (StoreUtils.EachSale).
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils

local QueryUtils = {}

local EachSale = StoreUtils.EachSale

-- ---------------------------------------------------------------- walking blocks

---@param guildIds integer[]
---@param sinceTime integer|nil blocks whose newest sale is older are skipped
---@return table cursor
function QueryUtils.NewCursor(guildIds, sinceTime, now)
    return { ids = guildIds, gi = 1, bi = 1, since = sinceTime or 0, read = 0, now = now }
end

---@param cursor table
---@param recordOf fun(guildId: integer): GuildSalesLedgerGuild|nil
---@return integer|nil guildId nil once every block has been handed out
---@return string|nil block
---@return integer|nil blockIndex
---A guild's lines (the sales folded: StoreActions) are handed out after its single blocks, where
---the cursor was given its `now`: then `cursor.span`, `cursor.number` say whose and
---`cursor.from`, `cursor.to` the stretch they hold (Store.LineSpan); nil for a single block.
function QueryUtils.NextBlock(cursor, recordOf)
    while true do
        local guildId = cursor.ids[cursor.gi]
        if not guildId then
            return nil, nil, nil
        end
        local record = recordOf(guildId)
        if record and cursor.bi > #record.blocks and cursor.now and not cursor.lines then
            -- The guild's spans of lines, oldest first, the days before the weeks: listed once a guild.
            local list = {}
            GSL.Store.EachLineSpan(record, function(span, number, blocks)
                for k = 1, #blocks do
                    list[#list + 1] = { span, number, k }
                end
            end)
            cursor.lines, cursor.li = list, 1
        end
        if cursor.lines and cursor.li <= #cursor.lines then
            local entry = cursor.lines[cursor.li]
            cursor.li = cursor.li + 1
            local blocks = record[entry[1]] and record[entry[1]][entry[2]]
            local block = blocks and blocks[entry[3]]
            if block then
                cursor.read = cursor.read + 1
                cursor.t0 = nil
                cursor.span, cursor.number = entry[1], entry[2]
                cursor.from, cursor.to = GSL.Store.LineSpan(entry[1], entry[2], cursor.now)
                if cursor.to > cursor.since then
                    return guildId, block, entry[3]
                end
            end
        elseif not record or cursor.bi > #record.blocks then
            cursor.gi = cursor.gi + 1
            cursor.bi = 1
            cursor.lines = nil
        else
            local k = cursor.bi
            cursor.bi = k + 1
            cursor.read = cursor.read + 1
            -- The record's form for the block handed out: a scan in the packed form has its t0
            -- (StoreUtils.EachSale's third argument), a guild's sales and today's scans none.
            cursor.t0 = record.v == 2 and record.t0 or nil
            cursor.span = nil
            -- (`cursor.only`, where set: a block of a scan in the packed form that holds none of the places a reading is
            -- for is passed over unread: the maintained Market store's round reads what its groups touch, no more:
            -- MarketStoreActions, console-0540.md F1)
            if (record.bn[k] or 0) >= cursor.since then
                if not (cursor.only and record.v == 2 and not cursor.only(record.blocks[k])) then
                    cursor.passed, cursor.lastId = 0, guildId
                    return guildId, record.blocks[k], k
                end
                -- (every third block passed over is handed out as an empty one, so a caller's own look at its deadline
                -- between blocks still comes: the tests of a long run of blocks are no one frame's work. It is handed
                -- out as the last trader's whose block was read, so a caller sets up no trader it reads nothing of.)
                cursor.passed = (cursor.passed or 0) + 1
                if cursor.passed >= 3 then
                    cursor.passed = 0
                    return cursor.lastId or guildId, "", k
                end
            end
        end
    end
end

-- ---------------------------------------------------------------- totals per item

---@return GuildSalesLedgerTotals
function QueryUtils.NewTotals()
    return { count = {}, units = {}, gold = {}, lo = {}, hi = {}, last = {}, lastUnit = {}, pace = {} }
end

---Count one sale. The newest sale is tracked whatever its age; the rest only from `since` on.
---@param totals GuildSalesLedgerTotals
---@param item integer
---@param quantity integer
---@param price integer
---@param time integer seconds since 1970
---@param since integer
---@return boolean counted the sale fell inside the stretch
function QueryUtils.AddSale(totals, item, quantity, price, time, since)
    if quantity <= 0 then
        return false
    end
    local unit = price / quantity
    -- The newest sale, whatever its age (an item's Last sold). How fast it sells is counted apart
    -- (QueryUtils.PaceAddSale): through 0.32.0 the second-newest sale's time said it.
    if time > (totals.last[item] or 0) then
        totals.last[item] = time
        totals.lastUnit[item] = unit
    end
    if time < since then
        return false
    end
    totals.count[item] = (totals.count[item] or 0) + 1
    totals.units[item] = (totals.units[item] or 0) + quantity
    totals.gold[item] = (totals.gold[item] or 0) + price
    local lo, hi = totals.lo[item], totals.hi[item]
    if not lo or unit < lo then
        totals.lo[item] = unit
    end
    if not hi or unit > hi then
        totals.hi[item] = unit
    end
    return true
end

---Count a line (an item's sales of one guild over a span, folded: StoreActions) by the share of
---its stretch [from, to) that lies inside [since, now]. Its lowest and highest price for one are
---not known (they are of single sales only). Where it is newer than the newest single sale known,
---it is the item's Last sold: at the middle of its stretch, at its average for one.
---@param totals GuildSalesLedgerTotals
---@param item integer
---@param sales integer
---@param units integer
---@param gold integer
---@param from integer
---@param to integer
---@param since integer
---@return number counted the sales counted inside the stretch (a share of the line's)
function QueryUtils.AddLine(totals, item, sales, units, gold, from, to, since)
    if units <= 0 then
        return 0
    end
    local at = math.floor((from + to) / 2)
    if at > (totals.last[item] or 0) then
        totals.last[item], totals.lastUnit[item] = at, gold / units
    end
    local share = StoreUtils.Share(from, to, since)
    if share <= 0 then
        return 0
    end
    totals.count[item] = (totals.count[item] or 0) + sales * share
    totals.units[item] = (totals.units[item] or 0) + units * share
    totals.gold[item] = (totals.gold[item] or 0) + gold * share
    return sales * share
end

---@param totals GuildSalesLedgerTotals
---@param block string
---@param since integer seconds since 1970
---@param allowed table<integer, boolean>|nil only these items, where given
---@param cursor table|nil QueryUtils.NextBlock's: where it says the block holds lines, they are counted by share
---@return integer counted sales inside the stretch
function QueryUtils.AddBlock(totals, block, since, allowed, cursor)
    local counted = 0
    if cursor and cursor.span then
        local from, to = cursor.from, cursor.to
        StoreUtils.EachLine(block, function(item, sales, units, gold)
            if not allowed or allowed[item] then
                counted = counted + QueryUtils.AddLine(totals, item, sales, units, gold, from, to, since)
            end
        end)
        return counted
    end
    EachSale(block, function(item, quantity, price, time)
        if not allowed or allowed[item] then
            if QueryUtils.AddSale(totals, item, quantity, price, time, since) then
                counted = counted + 1
            end
        end
    end)
    return counted
end

-- ---------------------------------------------------------------- the tooltip's wider stretches

---The stretches the tooltip's rows cover, in days: the Days counted, then 30 days, then
---everything kept, each only where it is longer than the one before and within what is kept.
---Everything kept is the sales' lines' 90 days (StoreUtils.KEEP_DAYS): the Keep setting is no
---longer read (the storage rework; its saved value stays and is ignored).
---@param firstDays integer the Days counted setting
---@param keepDays integer|nil what is kept; the lines' 90 days where nil
---@return integer[] rising: { 7, 30, 90 }, { 30, 90 }
function QueryUtils.Windows(firstDays, keepDays)
    keepDays = keepDays or StoreUtils.KEEP_DAYS
    local days = { math.max(1, firstDays) }
    local month = math.min(30, keepDays)
    if month > days[#days] then
        days[#days + 1] = month
    end
    if keepDays > days[#days] then
        days[#days + 1] = keepDays
    end
    return days
end

---Units sold and gold paid per item over one wider stretch. Nearly every item of the ledger has
---a sale in it, so both lists are filled from 1 up: a list without holes costs 16 bytes an
---item, a list with holes 40.
---
---A stretch read again takes the lists it has: two new lists an item list long, every reading,
---is memory the console's collector is slow to hand back.
---@param window GuildSalesLedgerWide|nil the stretch as it was read before, emptied and used again
---@param days integer
---@param since integer seconds since 1970
---@param items integer items in the ledger
---@return GuildSalesLedgerWide
function QueryUtils.NewWide(window, days, since, items)
    window = window or { units = {}, gold = {} }
    local units, gold = window.units, window.gold
    for position = 1, items do
        units[position], gold[position] = 0, 0
    end
    -- What lies past the item list (it was renumbered shorter) goes, wherever it lies: a sale
    -- added between readings can leave a hole, which the length operator stops at.
    for position in pairs(units) do
        if position > items then
            units[position], gold[position] = nil, nil
        end
    end
    window.days, window.since = days, since
    return window
end

---Count one sale in every wider stretch it falls into.
---@param wide GuildSalesLedgerWide[]
---@param item integer
---@param quantity integer
---@param price integer
---@param time integer seconds since 1970
function QueryUtils.AddWide(wide, item, quantity, price, time)
    for index = 1, #wide do
        local window = wide[index]
        if time >= window.since then
            window.units[item] = (window.units[item] or 0) + quantity
            window.gold[item] = (window.gold[item] or 0) + price
        end
    end
end

-- ---------------------------------------------------------------- how fast an item sold, as counts (0.33.0 to 0.37.2)
-- Kept for one version beside the sell rate that took their place (below): an item's account in the
-- log says them as `was=` (ExplainActions), so the first logs of the rate can be read against what
-- the counts would have shown. Nothing else reads them. To remove with that field.
-- One number an item, as through 0.32.0 (the Market's index keeps one), now of counts (the design
-- study; the user, 2026-12-06 15:20: "We can also add an "h" to the sells column for things that
-- sell hourly ... We can also add a "m" which is for items and stacks that sell like crazy,
-- numerous per hour"; 15:25: "You can just use "hours" and "minutes" rather than h and m"). Sales
-- are counted, not units: a stack of 200 bought once is one sale. Counted, each to what its pace
-- needs: c1 the sales of the last 24 hours (to 48: `minutes`), c3 of the last 3 days (to 24:
-- `hours`), and of the last 7, 14 and 28 days in tenths (to 2: `day` is c1, then `week`, `2 wk`,
-- `month`). The last 24 hours and 3 days come from single sales alone (an item's newest 100 hold
-- every sale of them below 100, and 100 above both lines); the longer ones take lines too, by the
-- share of a line's stretch inside them. Packed into one number:
--   c1 + 49 c3 + 1225 t7 + 25725 t14 + 540225 t28
local PACE_DAYS = { 1, 3, 7, 14, 28 }
local PACE_CAP = { 48, 24, 20, 20, 20 }
local PACE_UNIT = { 1, 1, 10, 10, 10 }         -- what one sale adds: the longer three in tenths
local PACE_BASE = { 1, 49, 1225, 25725, 540225 }
QueryUtils.PACE_DAYS = PACE_DAYS
QueryUtils.PACE_UNIT = PACE_UNIT     -- (DealsUtils.Tier reads a window's count in sales: count / unit)

---@param pace number|nil packed counts (QueryUtils.PaceAddSale's)
---@param index integer 1 to 5: 24 hours, 3 days, 7, 14, 28 days
---@return integer the count of that window (sales; the last three in tenths)
function QueryUtils.PaceCount(pace, index)
    return math.floor((pace or 0) / PACE_BASE[index]) % (PACE_CAP[index] + 1)
end

local function PaceAdd(pace, index, amount)
    pace = pace or 0
    local have = QueryUtils.PaceCount(pace, index)
    local add = math.min(PACE_CAP[index] - have, amount)
    if add <= 0 then
        return pace
    end
    return pace + add * PACE_BASE[index]
end

---Count one sale (or a going, at the start of the stretch between its two scans) at `time`.
---@param pace number|nil
---@param time integer
---@param now integer
---@return number pace
function QueryUtils.CountAddSale(pace, time, now)
    pace = pace or 0
    local age = now - time
    for index = 1, 5 do
        if age <= PACE_DAYS[index] * 86400 then
            pace = PaceAdd(pace, index, PACE_UNIT[index])
        end
    end
    return pace
end

---Count a line's sales (or goings) over its stretch [from, to) toward the 7, 14 and 28 days by
---the share of the stretch inside each (never toward the last 24 hours and 3 days: single sales say those).
---@param pace number|nil
---@param count number
---@param from integer
---@param to integer
---@param now integer
---@return number pace
function QueryUtils.CountAddLine(pace, count, from, to, now)
    pace = pace or 0
    for index = 3, 5 do
        local share = StoreUtils.Share(from, to, now - PACE_DAYS[index] * 86400)
        if share > 0 then
            pace = PaceAdd(pace, index, math.floor(count * share * 10 + 0.5))
        end
    end
    return pace
end

---Two counts together (the guilds' sales and the listings that went, or two of an item's places).
---@param a number|nil
---@param b number|nil
---@return number|nil nil where both are
function QueryUtils.CountSum(a, b)
    if not a then
        return b
    end
    if not b then
        return a
    end
    local pace = a
    for index = 1, 5 do
        pace = PaceAdd(pace, index, QueryUtils.PaceCount(b, index))
    end
    return pace
end

-- ---------------------------------------------------------------- how fast an item sells: the sell rate
-- One number an item, as before (the Market's index keeps one, the guilds' totals one), now of the
-- sell rate: what sold over the time each trader was watched (the demand design,
-- reports/demand/design.md, parts 1 and 3, as amended). The owner, 2026-12-07 about 03:00, of the
-- counts' last fix: "I'm not entirely convinced that the last fix was a legitimate fix ... I don't
-- know if we actually really thought it through." About 03:15: "Yeah, sales are about the listing,
-- no matter how many are in the stack. My purchases should not count, but my sales should count."
-- About 03:30: "Minute means up to an hour. Hour means any number of hours, really, just not a full
-- day. It's all really subjective, but it's just supposed to show ultra-fast sells, fast sells, and
-- quick sells. If it's a day amount, that's still relatively quick. Pretty much, I want to be able to
-- determine, if I listed a competitive price, how long I can expect to wait for the item to sell if
-- it's in a high-traffic area." About 03:40: "We don't want to rely too much on the guilds that I
-- happen to be a part of, because a lot of players that use this add-on might only be a part of one
-- trader guild (and not even in a very good place). They will have no idea, based on their own guild
-- sales data, what the actual flow of other traders is unless we get the snapshot inference correct."
-- This supersedes the counts back from now of 0.33.0 to 0.37.2 (above), whose words meant "two or
-- more sales in a day, a week, ...": the words now mean a wait.
--
-- The model, a rule for every item:
--   * A window is the time between two scans of one trader (a comparison, GoneUtils). A listing gone
--     in it counts as sold where no cheaper listing of the item stayed there, its seller did not put
--     it up anew and the player did not buy it (GoneUtils.LikelySale). One listing is one sale,
--     whatever its stack.
--   * Each going counts against its own trader's watched hours (never less than LEAST_H), the newest
--     evidence weighing most: an hour `age` hours back weighs e^(-age / TAU_H), over the last
--     HORIZON_H hours (the single records' reach). That is the item's rate at that trader; added up
--     over the traders it is r3, what sells of it a day across the traders watched. The guilds' own
--     sales, the player's included, are added evidence: their traders count as watched the whole time.
--   * Too little seen in those days (fewer than MIN_SALES): the flat rate of FLAT_H hours, r28, where
--     a folded line (of every trader together) counts against the traders' average watched hours.
--     Fewer than MIN_SALES there too: not known.
--   * The rate said is the one the evidence proves at PROVEN (the Poisson lower bound of the sales
--     counted): it never claims faster than the evidence holds.
--   * A listing stands at one trader, and what it sees of the rate depends on how far buyers search.
--     A buyer who goes from trader to trader takes the cheapest wherever it stands: of that part of
--     the buyers (SEARCH) a competitively priced listing sees the whole rate. The rest buy where they
--     stand: of them it sees its trader's share, the rate over the traders the item was on offer at
--     (the watched traders of other guilds that list it now, `carry`, counted by the Market's index
--     and by one item's read; those it went from, `went`; and, where the guilds sold it, every guild
--     of the player's with sales kept: which of them sold it is not kept by item). So the wait one competitively priced listing can expect at a busy trader is
--         24 h / (the proven rate x (SEARCH + (1 - SEARCH) / the traders it is on offer at))
--     and the word is read from the wait (WAITS, DealsUtils.Tier). One rule for every item, cheap or
--     dear. With one trader watched it is that trader's own rate; the more traders are watched, the
--     more of the market's flow is seen, and the wait is never shorter than what was seen proves.
--     A KNOWN LIMIT (found in review, 2026-12-07; the router's to decide): the searching part is of
--     the rate SEEN, added up over the traders rescanned, so the same market reads a longer wait to a
--     player who rescans few traders than to one who rescans many (one a day at every trader: a week
--     with one trader rescanned, hours with ten, minutes with sixty). It is what the player's rescans
--     prove, never more; it is not yet an estimate of the whole market's flow, which would need the
--     number of traders that list the item beyond those rescanned. And with many traders rescanned
--     a listing is given the whole searching flow, which leans short where many sellers tie at the
--     lowest price: the second study's queue (reports/flow/design.md) is the answer to that, not built.
--     "At a busy trader": the trader's share is the plain average over the traders the item is on
--     offer at, not weighted by each trader's traffic, so for the buyers who do not search the wait
--     is an average trader's (a busy one's is shorter); the searching part is the same at any trader.
-- Packed into one number, each part to its limit and never past it:
--   r3 400ths of a sale a day (18 bits) | n3 its sales (5) | r28 tenths of a sale in 28 days (12)
--   | n28 its sales (4) | carry (7) | went (5) | the guilds sold it (1) | carry is counted (1)
local RATE = {
    TAU_H = 48,             -- an hour this long ago weighs 1/e of one now
    LEAST_H = 12,           -- a trader watched less counts as watched this long: one short window cannot claim a fast rate
    HORIZON_H = 72,         -- the weighted rate reaches this far back (GoneUtils.SINGLE_DAYS: the single records)
    FLAT_H = 28 * 24,       -- the flat rate's stretch
    PROVEN = 0.8,           -- the rate said is the one the evidence proves at this level
    MIN_SALES = 2,          -- fewer sales than this prove no rate
    -- How far buyers search: the share of an item's sales that go to the cheapest listing wherever it
    -- stands. Read from the owner's log by the design's second study (reports/flow/design.md, its
    -- value_split.out): of 117 listings gone that count as sold, 70 went with no cheaper listing of the
    -- item standing at any other trader watched (17 of 25 of items worth 10,000 or more, 53 of 92 of
    -- cheaper ones). Against a cheaper one at a BUSY other trader, the study's other measure, it is 83
    -- of 117 (24 of 25 and 59 of 92). The router's word on it, 2026-12-07:
    -- "make it one rule that holds for cheap and dear items alike ... never a price threshold as a
    -- special case". THE EVIDENCE IS THIN: 117 sales over 35 hours of one player's scans, and a sale
    -- with no cheaper listing elsewhere does not prove its buyer looked elsewhere, so this is the most
    -- searching the log allows. One constant for every item and every player; an item's own share, read
    -- from its own goings against the listings standing elsewhere, is the next build's to weigh.
    SEARCH = 0.6,
    -- What is known of the traders now, set by GoneActions' Gone.Demand (asked through `refresh`): the
    -- traders of other guilds watched in FLAT_H (`watched`) and in HORIZON_H (`recent`), and the
    -- player's own guilds (`own`).
    watched = nil, recent = nil, own = 1, refresh = nil,
}
QueryUtils.RATE = RATE
-- The words' edges, in hours a competitively priced listing can expect to wait at a busy trader: one
-- table (the owner, 2026-12-07 about 03:30, above: minutes is under an hour, hours an hour up to a
-- day, day about a day; then a week, two weeks, four, as the words stood). { under this many hours, tier }
QueryUtils.WAITS = { { 1, 6 }, { 24, 5 }, { 48, 4 }, { 7 * 24, 3 }, { 14 * 24, 2 }, { 28 * 24, 1 } }

local floor, exp = math.floor, math.exp
local R3, R3_SIZE, R3_UNIT = 1, 262144, 400              -- 18 bits, in 400ths of a sale a day: to 655 a day
local N3, N3_SIZE = 2 ^ 18, 32
local R28, R28_SIZE, R28_UNIT = 2 ^ 23, 4096, 10          -- in tenths of a sale in FLAT_H: to 409
local N28, N28_SIZE = 2 ^ 35, 16
local CARRY, CARRY_SIZE = 2 ^ 39, 128
local WENT, WENT_SIZE = 2 ^ 46, 32
local OWN = 2 ^ 51
local COUNTED = 2 ^ 52                                    -- the highest: a rate stays under 2^53, whole in a number
-- The weighted hours of a trader watched the whole horizon: what a guild sale counts against.
local WHOLE_H = RATE.TAU_H * (1 - exp(-RATE.HORIZON_H / RATE.TAU_H))

local function Field(pace, base, size)
    return floor(pace / base) % size
end

local function Bump(pace, base, size, amount)
    amount = floor(amount + 0.5)
    local room = size - 1 - Field(pace, base, size)
    if amount > room then
        amount = room
    end
    if amount <= 0 then
        return pace
    end
    return pace + amount * base
end

-- The count the evidence proves: the mean whose Poisson chance of n sales or more is 1 - PROVEN.
local LOW = {}
for n = 1, N3_SIZE - 1 do
    local lo, hi = 0, n
    for _ = 1, 50 do
        local mid = (lo + hi) / 2
        local term, below = exp(-mid), 0
        for k = 0, n - 1 do
            below = below + term
            term = term * mid / (k + 1)
        end
        if 1 - below < 1 - RATE.PROVEN then
            lo = mid
        else
            hi = mid
        end
    end
    LOW[n] = lo
end

---@param n integer sales counted
---@return number the share of a rate over n sales that they prove at RATE.PROVEN (0 for none)
function QueryUtils.Proven(n)
    n = math.min(n, N3_SIZE - 1)
    return n >= 1 and LOW[n] / n or 0
end

---Count one sale of the guilds' at `time`: their traders are watched the whole time.
---@param pace number|nil
---@param time integer
---@param now integer
---@return number pace
function QueryUtils.PaceAddSale(pace, time, now)
    pace = pace or 0
    local age = math.max(0, (now - time) / 3600)
    if age <= RATE.HORIZON_H then
        pace = Bump(Bump(pace, R3, R3_SIZE, 24 * R3_UNIT * exp(-age / RATE.TAU_H) / WHOLE_H), N3, N3_SIZE, 1)
    end
    if age <= RATE.FLAT_H then
        pace = Bump(Bump(pace, R28, R28_SIZE, R28_UNIT), N28, N28_SIZE, 1)
        if Field(pace, OWN, 2) == 0 then
            pace = pace + OWN
        end
    end
    return pace
end

---Count a line's sales of the guilds' over its stretch [from, to), by the share of the stretch inside each reach.
---@param pace number|nil
---@param count number
---@param from integer
---@param to integer
---@param now integer
---@return number pace
function QueryUtils.PaceAddLine(pace, count, from, to, now)
    pace = pace or 0
    local share = StoreUtils.Share(from, to, now - RATE.FLAT_H * 3600)
    if share > 0 and count > 0 then
        pace = Bump(Bump(pace, R28, R28_SIZE, R28_UNIT * count * share), N28, N28_SIZE, count * share)
        if Field(pace, OWN, 2) == 0 then
            pace = pace + OWN
        end
    end
    local since = now - RATE.HORIZON_H * 3600
    share = StoreUtils.Share(from, to, since)
    if share > 0 and count > 0 then
        -- (An item past its newest 100 single sales inside the horizon: the line's part of it, at that part's middle.)
        local age = math.max(0, (now - (math.max(from, since) + math.min(to, now)) / 2) / 3600)
        pace = Bump(Bump(pace, R3, R3_SIZE, 24 * R3_UNIT * count * share * exp(-age / RATE.TAU_H) / WHOLE_H), N3, N3_SIZE, count * share)
    end
    return pace
end

---Count one listing that went and counts as sold (GoneUtils.LikelySale), at a trader of another
---guild than the player's, against that trader's watched hours.
---@param pace number|nil
---@param age number hours ago: the middle of the window it went in (which window is what the rate needs, not when inside it)
---@param windowHours number its window
---@param x3 number|nil the trader's weighted watched hours of the horizon (GoneUtils.Demand); nil or less than its own window's: its own window is what is known
---@param x28 number|nil its watched hours of the flat stretch
---@param another boolean|nil the trader is another than the item's last going was at (the traders it went from are counted)
---@return number pace
function QueryUtils.PaceAddGoing(pace, age, windowHours, x3, x28, another)
    pace = pace or 0
    age = math.max(0, age)
    windowHours = math.max(1, windowHours or 0)
    if age <= RATE.HORIZON_H then
        local weight = exp(-age / RATE.TAU_H)
        -- (Its own window is watched time whatever the comparisons hold: a search finds a listing gone with no comparison written.)
        local watched = math.max(x3 or 0, windowHours * weight)
        pace = Bump(Bump(pace, R3, R3_SIZE, 24 * R3_UNIT * weight / math.max(watched, RATE.LEAST_H * weight)), N3, N3_SIZE, 1)
    end
    if age <= RATE.FLAT_H then
        local watched = math.max(x28 or 0, windowHours)
        pace = Bump(Bump(pace, R28, R28_SIZE, R28_UNIT * RATE.FLAT_H / math.max(watched, RATE.LEAST_H)), N28, N28_SIZE, 1)
        if another then
            pace = Bump(pace, WENT, WENT_SIZE, 1)
        end
    end
    return pace
end

---Count a folded line's likely sales (of every trader of other guilds together, so of no trader):
---against the traders' average watched hours of the flat stretch.
---@param pace number|nil
---@param sales integer the line's likely sales
---@param age number hours ago (GoneUtils.LineTime's)
---@param meanX28 number|nil the watched traders' average watched hours (GoneUtils.Demand); nil or 0: a day
---@return number pace
function QueryUtils.PaceAddGoneLine(pace, sales, age, meanX28)
    pace = pace or 0
    if sales > 0 and age <= RATE.FLAT_H then
        local watched = (meanX28 and meanX28 > 0) and meanX28 or 24
        pace = Bump(Bump(pace, R28, R28_SIZE, R28_UNIT * sales * RATE.FLAT_H / math.max(watched, RATE.LEAST_H)), N28, N28_SIZE, sales)
        if Field(pace, WENT, WENT_SIZE) == 0 then
            pace = pace + WENT
        end
    end
    return pace
end

---Two rates together: the guilds' sales and the listings that went (other traders: their counts of
---traders add), or two of an item's places in the guilds' ledger (`same`: one set of traders).
---(No rate of the guilds' sales carries a count of traders today, so `same` changes nothing yet; it
---is kept so the sum stays right should one come to.)
---@param a number|nil
---@param b number|nil
---@param same boolean|nil both are of the same traders
---@return number|nil nil where both are
function QueryUtils.PaceSum(a, b, same)
    if not a then
        return b
    end
    if not b then
        return a
    end
    local pace = Bump(Bump(Bump(Bump(a, R3, R3_SIZE, Field(b, R3, R3_SIZE)), N3, N3_SIZE, Field(b, N3, N3_SIZE)), R28, R28_SIZE, Field(b, R28, R28_SIZE)), N28, N28_SIZE, Field(b, N28, N28_SIZE))
    local went, carry = Field(b, WENT, WENT_SIZE), Field(b, CARRY, CARRY_SIZE)
    if same then
        went, carry = math.max(0, went - Field(a, WENT, WENT_SIZE)), math.max(0, carry - Field(a, CARRY, CARRY_SIZE))
    end
    pace = Bump(Bump(pace, WENT, WENT_SIZE, went), CARRY, CARRY_SIZE, carry)
    if Field(b, OWN, 2) == 1 and Field(pace, OWN, 2) == 0 then
        pace = pace + OWN
    end
    if Field(b, COUNTED, 2) == 1 and Field(pace, COUNTED, 2) == 0 then
        pace = pace + COUNTED
    end
    return pace
end

---A rate whose traders that list the item are counted (the Market's index, one item's read): none yet.
---@param pace number|nil
---@return number|nil
function QueryUtils.PaceCounted(pace)
    if pace and Field(pace, COUNTED, 2) == 0 then
        return pace + COUNTED
    end
    return pace
end

---One watched trader of another guild more that lists the item now.
---@param pace number|nil
---@param traders integer|nil how many (1 where nil)
---@return number|nil
function QueryUtils.PaceCarry(pace, traders)
    if not pace then
        return nil
    end
    return Bump(QueryUtils.PaceCounted(pace), CARRY, CARRY_SIZE, traders or 1)
end

---A rate in the place of another of the same item (gear's fastest kind): the count of the traders
---that list it is the item's, and stays.
---@param pace number|nil the rate that takes the place
---@param was number|nil the one it takes the place of
---@return number|nil
function QueryUtils.PaceTake(pace, was)
    if not pace then
        return nil
    end
    pace = pace - Field(pace, CARRY, CARRY_SIZE) * CARRY
    return QueryUtils.PaceCarry(pace, was and Field(was, CARRY, CARRY_SIZE) or 0)
end

---A rate's parts.
---@param pace number|nil
---@return number r3 sales a day over the weighted horizon, added up over the traders
---@return integer n3 the sales it is of
---@return number r28 sales a day over the flat stretch
---@return integer n28
---@return integer carry watched traders of other guilds that list it now
---@return integer went those it went from
---@return boolean own the guilds sold it
---@return boolean counted carry is counted
function QueryUtils.PaceRead(pace)
    pace = pace or 0
    return Field(pace, R3, R3_SIZE) / R3_UNIT, Field(pace, N3, N3_SIZE), Field(pace, R28, R28_SIZE) / R28_UNIT / (RATE.FLAT_H / 24), Field(pace, N28, N28_SIZE),
        Field(pace, CARRY, CARRY_SIZE), Field(pace, WENT, WENT_SIZE), Field(pace, OWN, 2) == 1, Field(pace, COUNTED, 2) == 1
end

---The wait a rate gives: how long one competitively priced listing of the item can expect to stand
---at a busy trader before it sells: 24 h / (the proven rate x (SEARCH + (1 - SEARCH) / offer)).
---`offer`, the traders the item is on offer at: the player's own guilds where they sold it, and of
---the other guilds' watched traders those that list it now and those it went from as one set. Which
---of the traders it went from still list it is not kept (that would be a table an item a trader),
---so the two counts are joined as two sets that overlap by chance do: carry + went x (1 - carry /
---watched). Where carry is not counted (a rate read with no index and no read of the item: a trader's
---rows before the Market is built) the other guilds' part is shared over every watched trader, the
---slowest reading. On the weighted horizon the counts are scaled to the traders watched in it.
---@param pace number|nil
---@return number|nil hours nil where no rate is proved (fewer than RATE.MIN_SALES sales in either stretch)
---@return integer n the sales the rate is of (where none is proved, the most known in either stretch)
---@return number perDay the rate added up over the traders, sales a day
---@return number proven of it, what the sales prove
---@return number offer the traders it is on offer at
---@return integer days the stretch it is of: 3 (weighted) or 28 (flat); 0 where none
function QueryUtils.PaceWait(pace)
    if not pace then
        return nil, 0, 0, 0, 0, 0
    end
    if RATE.refresh then
        RATE.refresh()
    end
    local r3, n3, r28, n28, carry, went, own, counted = QueryUtils.PaceRead(pace)
    local rate, n, days = r3, n3, 3
    if n3 < RATE.MIN_SALES or r3 <= 0 then
        rate, n, days = r28, n28, 28
    end
    if n < RATE.MIN_SALES or rate <= 0 then
        return nil, math.max(n3, n28), 0, 0, 0, 0
    end
    local watched = RATE.watched or 0
    local others
    if counted then
        others = carry + went * (1 - (watched > 0 and math.min(1, carry / watched) or 0))
    elseif went > 0 then
        others = math.max(went, watched)
    else
        others = 0
    end
    if days == 3 and watched > 0 and RATE.recent and RATE.recent < watched then
        others = math.max(went > 0 and 1 or 0, others * RATE.recent / watched)
    end
    local offer = math.max(1, (own and math.max(1, RATE.own or 1) or 0) + others)
    local proven = rate * QueryUtils.Proven(n)
    return 24 / (proven * (RATE.SEARCH + (1 - RATE.SEARCH) / offer)), n, rate, proven, offer, days
end

---What is known of the traders, for PaceWait (GoneUtils.Demand's figures; GoneActions sets them, a check may).
---@param demand table|nil { watched, recent, own }; nil: nothing known
function QueryUtils.RateSet(demand)
    RATE.watched, RATE.recent, RATE.own = demand and demand.watched or nil, demand and demand.recent or nil, demand and demand.own or 1
end

---An item's rate over the places the ledger holds it under (one set of traders: the guilds').
---@param totals GuildSalesLedgerTotals
---@param positions integer[]
---@return number|nil pace the packed rate (DealsUtils.Tier says the word); nil where none is known
---@return nil (through 0.32.0 the newest sale's time)
function QueryUtils.Pace(totals, positions)
    local pace = nil
    for _, item in ipairs(positions) do
        pace = QueryUtils.PaceSum(pace, totals.pace[item], true)
    end
    return pace, nil
end

-- ---------------------------------------------------------------- the flow: the wait at a price
-- The second half of the demand model (gsl-flowbuild, 2026-12-07): reports/flow/design.md as its
-- verifier amended it (reports/flow-verify/report.md, amendments 1 to 12) and as the router called it.
-- The owner, 2026-12-07 about 04:15: "that's the main value that the add-on gives, which TSC does not
-- give: we're going to have live, real-time scans ... whereas TSC is a static snapshot that could be
-- weeks old ... We're going to have all these change-over-time metrics ... That flow metric stuff is
-- going to be the main value" and "I just want to hope that you stay logical about it". About 03:30:
-- "I want to be able to determine, if I listed a competitive price, how long I can expect to wait for
-- the item to sell if it's in a high-traffic area." Of a deal's competition: "Some things in this game
-- sell like crazy, so having only two others is not a big deal. If it's an expensive item that doesn't
-- sell very frequently, then, yeah. Also, if it's in a low-traffic area, that's another factor ... It
-- all kind of hinges on the flow of traffic and demand, not necessarily just two within 15%. It's got
-- to be, I think, more intelligent than that."
--
-- One function carries the model, the wait at a price:
--     W(p) = max(W1, 24 h x (A(p) + 1) / R)
-- the slower of the wait at the front of a busy trader (W1: the first half's QueryUtils.PaceWait) and
-- the time the item's whole flow (R: the proven rate, sales a day) takes to clear the listings ahead
-- plus this one. The two are never added, because W1 already spreads the flow over the traders whose
-- listings A counts (amendment 1; the design's W1 + A / R counted the other traders twice).
-- A(p) is the current listings cheaper than p, each by its trader's share of a busy trader's traffic;
-- one at the same price counts half (a buyer takes either).
-- The first half is read through its own functions (the rate and W1: PaceWait; a trader's traffic and
-- the busy line: GoneUtils.Demand): no second way to work them out is made here.
--
-- EVERY number of the flow is in this one table (the router, 2026-12-07: "every number of the model
-- sits in one named table with a comment that says what it means in the model's own units and what
-- evidence it rests on; a number you find is fitted to a handful of his items is replaced by a
-- quantity of the model, or reported as an open choice, never kept silently").
local FLOW = {
    -- What a quiet trader's listing counts for among those ahead: min(1, QUIET_K x its trader's traffic
    -- / the busy line). A ratio of traffic. AN OPEN CHOICE, RESTING ON 3 SALES: in the owner's log a
    -- listing at a trader from half the busy line up sold as fast as one at a busy trader (16 likely
    -- sales over 243 listing-hours against 49 over 1,527), and one at a trader under half the line
    -- (mean 0.28 of it) about 0.39 as fast, which is 3 likely sales over 239 listing-hours
    -- (reports/flow/flow.out, the hazard by traffic band). 2 gives 0.56 there and the plain ratio 0.28:
    -- the data lie between. No deal, confidence or arrow of his log differs at 0.5, 1, 2 or 4
    -- (reports/flow-verify/sens.out). Built as amendment 10 says; the `share check` line of a
    -- comparison (GoneActions) is there so weeks of exports can set it.
    -- (The owner, 2026-12-07 about 04:45, through the router: "when calculating the throughput of a guild in a
    -- city it might make sense to consider the total number of listings which might be indicative of member
    -- counts, and average value of the listings because expensive ones probably sell less frequently. Just
    -- food for thought". Tried on his log, reports/flow-build/trader_trial.out: a trader's listings sold a day
    -- ranks with its store's size (0.91); turnover per listing a day agrees with it in rank (0.94), moves the
    -- band of 5 of 25 traders, all small stores, and no deal or confidence; sales observed over those expected
    -- of its own listings at each item's rate, which cancels size and mix, rests on 43 sales over 17 traders and
    -- agrees with neither (-0.02). So the share reads the first half's traffic as amendment 10 has it, and the
    -- measure that cancels both needs a figure saved a comparison: an open choice, designed in the report.)
    QUIET_K = 2,
    -- The recent stretch, in hours: the sales NOW's recent side is the median of, and the room of the clear
    -- price (no more may stand ahead of it than the item sells in this stretch). A time; the rate's own
    -- (RATE.TAU_H, 48 h: an hour that long ago weighs 1/e of one now), not a number of the flow's. THE
    -- OUTCOME HANGS ON IT (reports/flow-verify/sens.out): at 24 h four of the owner's Rosin deals go and
    -- seven arrows change, at 96 h a Dreugh Wax deal is kept and three arrows change.
    RECENT_H = RATE.TAU_H,
    -- The room of the clear price is never under this many listings: one or two cheaper listings are deals
    -- or flukes, the third makes a price (FinderUtils.CROWD - 1, "three are the price"; a check holds the two
    -- together). A count, the same for every item. The Warcaller's lead's confidence reads 17 at 1, 30 at 2
    -- and 43 at 4; no deal of his log moves with it.
    ROOM_MIN = 2,
    -- The sales a side has to hold before it says a price: NOW's recent side, each side of the speed. A
    -- count: the three the price rule asks of known sales before it anchors on them (FinderUtils.MIN_SOLD,
    -- GoneUtils.MIN_SALES, DealsUtils.MIN_GUILD_SALES; a check holds them together). No interval stands
    -- behind it: at 2 or at 6 arrows of his log change, so a speed is said only with both sides' counts.
    MIN_SALES = 3,
    -- How far back NOW's recent side reaches for its newest MIN_SALES sales where the recent stretch holds
    -- fewer (amendment 4), and how far back the speed's older side reaches: the days a line a day is kept
    -- (GoneUtils.DAY_LINE_DAYS, 14 days; a check holds the two together).
    REACH_H = 14 * 24,
    -- A listing gone inside one scan window under this share of Fair Price is a bargain taken, not a sale
    -- of the market (amendment 5): it counts in the rate, and not in NOW or the speed. A ratio of price.
    -- AN OPEN CHOICE: it is the lower edge of the design's "competitive" band (0.9 to 1.0 x Fair), and
    -- rests on two items of the owner's log read without his guilds' sales (the Regulus' seven at 0.49 x
    -- Fair, gone within the hour; the Mudcrab Chitin's).
    BARGAIN = 0.9,
    -- The arrow's steps, in percent a day the price moves: under the first no arrow (steady), from it one
    -- arrow, from the second two, from the third two in colour (green rising, red falling). Display only:
    -- no figure reads them. AN OPEN CHOICE (the design's choices 1 and 2; the owner asked for "a rising or
    -- falling symbol, probably colored too, based on how rapidly it is up or down"): halved or doubled,
    -- seven or eight of the 20 arrows of his log change step or colour.
    STEPS = { 0.5, 2, 5 },
    -- The two sides of a speed are read as this many days apart at the least: a speed is a day's, and two
    -- sides hours apart would blow a small difference up. A time.
    APART_DAYS = 1,
    -- The TSC gap's words are said where what the item goes for stands this far from TSC's figure, either
    -- way (a quarter more, or TSC a quarter more than it). Display only: no figure reads it. AN OPEN CHOICE
    -- (the design's "25 % or more"; the verifier's count on the owner's 20 items: at an eighth 12 get the
    -- words, at a quarter 9, at a half 6).
    TSC_GAP = 0.25,
    -- DIAGNOSTICS ONLY (the `flowspeed` line of an item's account; no figure and no surface reads them): supply
    -- is counted at or under SUPPLY x Fair; an old dear going went at SUPPLY x Fair or more after standing
    -- DEAR_H or longer; a competitive listing's age counts where its trader's share is WHOLE (a listing
    -- there counts whole: half the busy line's traffic or more, as the trial has it). The design's ratios,
    -- which the verifier's halving and doubling found to move no figure.
    DIAG = { SUPPLY = 1.1, DEAR_H = 7 * 24, WHOLE = 1 },
}
QueryUtils.FLOW = FLOW

---What one listing ahead counts for, by where it stands: its trader's share of a busy trader's traffic.
---@param traffic number|nil its trader's traffic (Gone.Traffic: listings sold a day); nil: no figure
---@param busy number|nil the busy line (GoneUtils.Demand's `busy`); nil: none known
---@return number share 0 to 1; 1 with no figure (the cautious side: it counts in full)
function QueryUtils.FlowShare(traffic, busy)
    if not traffic or not busy or busy <= 0 then
        return 1
    end
    return math.max(0, math.min(1, FLOW.QUIET_K * traffic / busy))
end

---A(p): what stands ahead of a listing put up at `price`.
---@param line table an item's current listings, cheapest first, as one flat list: [2k - 1] the k-th's price for one, [2k] its share (FlowShare); `n` how many
---@param price number
---@param skip integer|nil a listing left out (the one a deal buys): its place k in the line
---@return number ahead the cheaper ones by their shares, and half of each at the same price
---@return integer cheaper how many are cheaper, counted whole
---@return integer tied how many stand at the same price
function QueryUtils.FlowAhead(line, price, skip)
    local ahead, cheaper, tied = 0, 0, 0
    for k = 1, line.n or 0 do
        local each = line[2 * k - 1]
        if each > price then
            break
        end
        if k ~= skip then
            if each < price then
                ahead, cheaper = ahead + line[2 * k], cheaper + 1
            else
                ahead, tied = ahead + line[2 * k] / 2, tied + 1
            end
        end
    end
    return ahead, cheaper, tied
end

---W(p): how long a listing can expect to wait at a busy trader with `ahead` standing ahead of it.
---@param pace number|nil the item's packed rate
---@param ahead number|nil FlowAhead's (0 where nil: the front)
---@return number|nil hours nil where no rate is proved
---@return number|nil w1 the front's wait (PaceWait)
---@return number|nil proven the proven rate, sales a day
function QueryUtils.FlowWait(pace, ahead)
    local w1, _n, _perDay, proven = QueryUtils.PaceWait(pace)
    if not w1 or proven <= 0 then
        return nil, nil, nil
    end
    return math.max(w1, 24 * ((ahead or 0) + 1) / proven), w1, proven
end

-- ---------------------------------------------------------------- the flow: NOW, and confidence read against it
-- NOW is what the item goes for now (the design's rule C, amendments 4 and 5): the lower of
--   the clear price: the highest price at or under Fair Price under which no more stands, by traffic,
--     than the item sells in the recent stretch (ROOM_MIN listings at the least), and
--   the recent side: the median of its sales of the recent stretch where there are MIN_SALES; with
--     fewer, of the newest MIN_SALES kept, back to REACH_H (so a low run of sales does not stop
--     counting as it ages while nothing newer says otherwise: amendment 4); with fewer in all, none.
-- A fast seller carries its crowd (the owner: "Some things in this game sell like crazy, so having
-- only two others is not a big deal"); a slow one clears only where two stand ahead. A rising price
-- changes no figure (the router's call c, the design's choice 3): NOW is never above Fair Price.
-- Confidence read against NOW is the figure x min(1, NOW / Fair): one figure, and it only ever lowers.

---The clear price of a line.
---@param line table FlowAhead's
---@param fair number the Fair Price
---@param proven number|nil the proven rate, sales a day; nil or 0: none proved
---@param skip integer|nil a listing left out: its place in the line
---@return number clear the highest of Fair and the listings' prices at or under it with no more ahead than the room; the cheapest where even that has more
---@return number room listings, by traffic
function QueryUtils.FlowClear(line, fair, proven, skip)
    local room = math.max(FLOW.ROOM_MIN, (proven or 0) * FLOW.RECENT_H / 24)
    -- One walk up the line: at a price the listings cheaper are ahead in full and those at it by half, so
    -- what is ahead only grows with the price, and the last price that fits is the highest.
    local below, clear, cheapest = 0, nil, nil
    local k, n = 1, line.n or 0
    while k <= n do
        local each = line[2 * k - 1]
        if each > fair then
            break
        end
        local at = 0
        while k <= n and line[2 * k - 1] == each do
            if k ~= skip then
                at = at + line[2 * k]
                cheapest = cheapest or each
            end
            k = k + 1
        end
        if each < fair then
            if below + at / 2 <= room then
                clear = each
            end
            below = below + at
        elseif below + at / 2 <= room then
            return fair, room
        else
            return clear or cheapest or fair, room
        end
    end
    if below <= room then
        return fair, room
    end
    return clear or cheapest or fair, room
end

---Whether a listing gone that counts as sold counts as a sale of the market, in NOW and in the speed (amendment 5).
---@param each number its price for one
---@param fair number the Fair Price
---@param stoodHours number how long it had stood when last seen
---@param windowHours number the window it went in
---@return boolean false: a bargain taken (seen in a single scan, under BARGAIN x Fair)
function QueryUtils.FlowCounts(each, fair, stoodHours, windowHours)
    return each >= FLOW.BARGAIN * fair or stoodHours > windowHours
end

---The middle of sales by their counts: the price at which half of them is reached (of an even number, the mean of the two in the middle).
---@param entries table[] { value, count }, put in order here
---@param total integer the counts together
---@return number
local function WeightedMiddle(entries, total)
    table.sort(entries, function(a, b) return a[1] < b[1] end)
    local lowAt, highAt, seen = (total + 1) / 2, (total + 2) / 2, 0
    local low, high = nil, nil
    lowAt, highAt = floor(lowAt), floor(highAt)
    for _, one in ipairs(entries) do
        seen = seen + one[2]
        if not low and seen >= lowAt then
            low = one[1]
        end
        if seen >= highAt then
            high = one[1]
            break
        end
    end
    return (low + high) / 2
end

QueryUtils.FlowMiddle = WeightedMiddle

---NOW's recent side (amendment 4).
---@param sales table an item's sales as one flat list: [3k - 2] hours ago, [3k - 1] the price for one, [3k] how many (a single sale 1; a folded line its sales); `n` how many entries
---@return number|nil median nil with fewer than MIN_SALES sales inside REACH_H
---@return integer used the sales it is of
---@return string|nil how "recent" (those of the recent stretch) or "newest" (the newest MIN_SALES kept)
function QueryUtils.FlowRecent(sales)
    local entries, total = {}, 0
    for k = 1, sales.n or 0 do
        if sales[3 * k - 2] <= FLOW.RECENT_H and sales[3 * k] > 0 then
            entries[#entries + 1] = { sales[3 * k - 1], sales[3 * k] }
            total = total + sales[3 * k]
        end
    end
    total = floor(total + 0.5)
    if total >= FLOW.MIN_SALES then
        return WeightedMiddle(entries, total), total, "recent"
    end
    -- Fewer in the recent stretch: the newest MIN_SALES kept, however old, back to REACH_H.
    local byAge = {}
    for k = 1, sales.n or 0 do
        if sales[3 * k - 2] <= FLOW.REACH_H and sales[3 * k] > 0 then
            byAge[#byAge + 1] = k
        end
    end
    table.sort(byAge, function(a, b) return sales[3 * a - 2] < sales[3 * b - 2] end)
    entries, total = {}, 0
    for _, k in ipairs(byAge) do
        local take = math.min(floor(sales[3 * k] + 0.5), FLOW.MIN_SALES - total)
        if take > 0 then
            entries[#entries + 1] = { sales[3 * k - 1], take }
            total = total + take
        end
        if total >= FLOW.MIN_SALES then
            return WeightedMiddle(entries, total), total, "newest"
        end
    end
    return nil, total, nil
end

---NOW: what the item goes for now.
---@param clear number FlowClear's
---@param recent number|nil FlowRecent's
---@return number
function QueryUtils.FlowNow(clear, recent)
    if recent and recent < clear then
        return recent
    end
    return clear
end

---Confidence read against NOW: the figure x min(1, NOW / Fair). It only ever lowers.
---@param figure integer|nil the confidence figure (FinderUtils.Confidence); nil: none
---@param now number|nil
---@param fair number|nil
---@return integer|nil
function QueryUtils.FlowConfidence(figure, now, fair)
    if not figure or not now or not fair or fair <= 0 then
        return figure
    end
    return math.max(1, floor(figure * math.min(1, now / fair) + 0.5))
end

-- ---------------------------------------------------------------- the flow: the deal
-- A deal as a question of flow (the design's rule D, amendments 6 to 9). The owner, 2026-12-07: "When
-- you're looking for a deal, what matters is that it's an outlier, that it's an anomaly, and that I
-- should buy it because I can definitely sell it for a profit. If we're comparing it with the fair
-- price and the fair price is wrong or outdated, there are tons of other listings, and it's not really
-- a deal." So: bought and put up again at a busy trader, at what price does it sell within the limit,
-- and what is left?
--   r* is the highest price at or under NOW at which the wait fits the limit, the bought listing left
--     out of those ahead; under NOW the candidates stand just under a listing ahead.
--   A bought stack resells as k = ceil(stack / the middle stack the item's sales were of) listings,
--     and its wait is W(r*) + 24 h x (k - 1) / R (amendment 6): 18 leads sold singly are 18 sales.
--   It is a deal where 0.92 x r* x stack - paid leaves the floor the add-on gives the item today
--     (DealsUtils.Floor: amendment 7), which DealsUtils.Flow asks.
--   The limit is the "Deals: sells at least" step read as a wait, off the Sells ladder's own edges
--     (WAITS: four weeks, two weeks, a week, two days, a day, an hour); at 0, any item, there is no
--     limit and r* is NOW (amendment 8).
--   What decides (amendment 9): the resale's cap at NOW decides most deals; the limit decides only
--     the items whose wait at NOW exceeds it (a slow seller behind its queue, or a stack that resells
--     as many listings). On the owner's log the kept set is the same at a limit of 7, 14 or 30 days.

---The limit of a deal's wait: the "Deals: sells at least" step read as a wait.
---@param minTier integer|nil the step (Deals.Rule's `minTier`); 0 or nil: any item
---@return number|nil hours nil: no limit
function QueryUtils.FlowLimit(minTier)
    for _, edge in ipairs(QueryUtils.WAITS) do
        if edge[2] == minTier then
            return edge[1]
        end
    end
    return nil
end

---How many listings a bought stack resells as (amendment 6).
---@param stack integer
---@param soldStack number|nil the middle stack the item's sales were of; nil: none known (sold singly, the cautious side)
---@return integer lots 1 at the least
function QueryUtils.FlowLots(stack, soldStack)
    return math.max(1, math.ceil(stack / math.max(1, soldStack or 1)))
end

---r*: the price a bought listing resells at.
---@param line table FlowAhead's
---@param now number NOW, worked with the bought listing left out
---@param pace number|nil the item's packed rate
---@param limit number|nil hours (FlowLimit); nil: no limit
---@param skip integer|nil the bought listing's place in the line
---@param lots integer|nil FlowLots'
---@return number|nil resale nil where no rate is proved under a limit, or no price fits it
---@return number|nil wait hours until the last of its lots sells; nil with no rate; with no resale, the wait at the front
---@return string|nil why with no resale: "rate" (none proved) or "wait" (even the front waits past the limit)
function QueryUtils.FlowResale(line, now, pace, limit, skip, lots)
    local w1, _n, _perDay, proven = QueryUtils.PaceWait(pace)
    if not w1 or proven <= 0 then
        if limit then
            return nil, nil, "rate"
        end
        return now, nil, nil
    end
    local extra = 24 * (math.max(1, lots or 1) - 1) / proven
    local wait = math.max(w1, 24 * (QueryUtils.FlowAhead(line, now, skip) + 1) / proven) + extra
    if not limit or wait <= limit then
        return now, wait, nil
    end
    -- Just under each listing at or under NOW, the dearest first: those cheaper are ahead in full.
    local prices, belows, below = {}, {}, 0
    local k, n = 1, line.n or 0
    while k <= n and line[2 * k - 1] <= now do
        local each, at = line[2 * k - 1], 0
        local counted = false
        while k <= n and line[2 * k - 1] == each do
            if k ~= skip then
                at, counted = at + line[2 * k], true
            end
            k = k + 1
        end
        if counted then
            prices[#prices + 1], belows[#belows + 1] = each, below
            below = below + at
        end
    end
    for index = #prices, 1, -1 do
        wait = math.max(w1, 24 * (belows[index] + 1) / proven) + extra
        if wait <= limit then
            return prices[index], wait, nil
        end
    end
    return nil, math.max(w1, 24 / proven) + extra, "wait"
end

-- ---------------------------------------------------------------- the flow: the price's speed
-- How fast the price moves, in percent a day (the design's rule B, amendment 2). The owner, 2026-12-07
-- about 04:15: "I like the idea of adding a rising or falling symbol, probably colored too, based on
-- how rapidly it is up or down, seemingly."
--     speed = (recent / older) ^ (1 / the days between the two sides' middles) - 1
-- Both sides are made by ONE fold, the one a line a day is made by: the guilds' sales as their gold
-- over their units, the listings gone as their middle price for one (GoneUtils.MiddleOf), each
-- weighing its sales; a side's price is its lines weighed so, its middle their sales' mean age. The
-- recent side is the sales of the recent stretch (RECENT_H); the older side everything kept before
-- it, to REACH_H: the single records past the stretch folded the same way, and the lines a day. With
-- fewer than MIN_SALES sales on either side the speed is not known. Fair Price is never the older
-- side (the design's prototype fell back on it: the gap NOW already reads, counted a second time).
-- A rising price changes no figure; a falling one enters NOW through the recent sales themselves.

---A side of a speed, empty.
---@return table { gold: the lines' prices times their sales, n: their sales, age: their ages times their sales }
function QueryUtils.FlowSide()
    return { gold = 0, n = 0, age = 0 }
end

---One line into a side.
---@param side table FlowSide's
---@param price number|nil the line's price for one
---@param sales number the sales it is of
---@param hoursAgo number its middle
function QueryUtils.FlowSideAdd(side, price, sales, hoursAgo)
    if price and price > 0 and sales > 0 then
        side.gold, side.n, side.age = side.gold + price * sales, side.n + sales, side.age + hoursAgo * sales
    end
end

---The speed two sides say.
---@param recent table FlowSide's
---@param older table
---@return number|nil speed percent a day; nil: not known (fewer than MIN_SALES sales on either side)
---@return number|nil days between the sides' middles (APART_DAYS at the least)
function QueryUtils.FlowSpeed(recent, older)
    if recent.n < FLOW.MIN_SALES or older.n < FLOW.MIN_SALES then
        return nil, nil
    end
    local days = math.max(FLOW.APART_DAYS, (older.age / older.n - recent.age / recent.n) / 24)
    return 100 * (((recent.gold / recent.n) / (older.gold / older.n)) ^ (1 / days) - 1), days
end

---The arrow a speed has.
---@param speed number|nil percent a day
---@return integer|nil step 0 steady (no arrow); 1 one arrow, 2 two, 3 two in colour; negative falling; nil: not known (no arrow)
function QueryUtils.FlowStep(speed)
    if not speed then
        return nil
    end
    local size, step = math.abs(speed), 0
    for index, from in ipairs(FLOW.STEPS) do
        if size >= from then
            step = index
        end
    end
    return (speed < 0 and step > 0) and -step or step
end

---A block read once for the tooltip: the totals of the first stretch and the wider stretches, and
---how fast each item sells. A block of lines (`cursor.span`) counts by share.
---@param totals GuildSalesLedgerTotals
---@param wide GuildSalesLedgerWide[]
---@param block string
---@param since integer where the first stretch begins
---@param cursor table|nil QueryUtils.NextBlock's (its `now` and, for a block of lines, its stretch)
---@return number counted sales inside the first stretch
function QueryUtils.AddStatsBlock(totals, wide, block, since, cursor)
    local counted = 0
    local now = cursor and cursor.now
    if cursor and cursor.span then
        local from, to = cursor.from, cursor.to
        StoreUtils.EachLine(block, function(item, sales, units, gold)
            counted = counted + QueryUtils.AddLine(totals, item, sales, units, gold, from, to, since)
            for index = 1, #wide do
                local share = StoreUtils.Share(from, to, wide[index].since)
                if share > 0 then
                    wide[index].units[item] = (wide[index].units[item] or 0) + units * share
                    wide[index].gold[item] = (wide[index].gold[item] or 0) + gold * share
                end
            end
            totals.pace[item] = QueryUtils.PaceAddLine(totals.pace[item], sales, from, to, now)
        end)
        return counted
    end
    EachSale(block, function(item, quantity, price, time)
        if QueryUtils.AddSale(totals, item, quantity, price, time, since) then
            counted = counted + 1
        end
        if quantity > 0 then
            QueryUtils.AddWide(wide, item, quantity, price, time)
            if now then
                totals.pace[item] = QueryUtils.PaceAddSale(totals.pace[item], time, now)
            end
        end
    end)
    return counted
end

---One item's figures, added up over the places the ledger holds it at (one, or several where
---its id is held under more than one key).
---@param totals GuildSalesLedgerTotals over the first stretch
---@param wide GuildSalesLedgerWide[]|nil
---@param positions integer[]
---@return GuildSalesLedgerFigures|nil nil where none of them has a sale on record
function QueryUtils.Figures(totals, wide, positions)
    local figures = { count = 0, units = 0, gold = 0, lo = nil, hi = nil, last = nil, lastUnit = nil, wide = {} }
    for _, item in ipairs(positions) do
        figures.count = figures.count + (totals.count[item] or 0)
        figures.units = figures.units + (totals.units[item] or 0)
        figures.gold = figures.gold + (totals.gold[item] or 0)
        local lo, hi, last = totals.lo[item], totals.hi[item], totals.last[item]
        if lo and (not figures.lo or lo < figures.lo) then
            figures.lo = lo
        end
        if hi and (not figures.hi or hi > figures.hi) then
            figures.hi = hi
        end
        if last and (not figures.last or last > figures.last) then
            figures.last, figures.lastUnit = last, totals.lastUnit[item]
        end
    end
    if not figures.last then
        return nil
    end
    -- When the second-newest sale was: the item's pace (DealsUtils.Tier).
    figures.second = (QueryUtils.Pace(totals, positions))
    for index, window in ipairs(wide or {}) do
        local units, gold = 0, 0
        for _, item in ipairs(positions) do
            units = units + (window.units[item] or 0)
            gold = gold + (window.gold[item] or 0)
        end
        figures.wide[index] = { days = window.days, units = units, gold = gold }
    end
    return figures
end

---@param totals GuildSalesLedgerTotals
---@return integer[] positions of the items with a sale inside the stretch
---@return integer sales
---@return integer gold
function QueryUtils.ItemsSold(totals)
    local positions, sales, gold = {}, 0, 0
    for item, count in pairs(totals.count) do
        if count > 0 then
            positions[#positions + 1] = item
            sales = sales + count
            gold = gold + (totals.gold[item] or 0)
        end
    end
    return positions, sales, gold
end

---@param totals GuildSalesLedgerTotals
---@param item integer
---@return number average price for one (gold paid over items sold); 0 without a sale
function QueryUtils.Average(totals, item)
    local units = totals.units[item] or 0
    if units <= 0 then
        return 0
    end
    return (totals.gold[item] or 0) / units
end

---Orders for the item rows: what the number is, and a row's number.
QueryUtils.ITEM_SORTS = { "units", "sales", "gold", "average", "cheapest", "recent", "name" }

---@param mode string a member of ITEM_SORTS
---@param totals GuildSalesLedgerTotals
---@param item integer
---@return number the figure the mode orders by (highest first; "cheapest" lowest first)
function QueryUtils.ItemFigure(mode, totals, item)
    if mode == "sales" then
        return totals.count[item] or 0
    elseif mode == "gold" then
        return totals.gold[item] or 0
    elseif mode == "average" or mode == "cheapest" then
        return QueryUtils.Average(totals, item)
    elseif mode == "recent" then
        return totals.last[item] or 0
    end
    return totals.units[item] or 0
end

---Put item positions in a mode's order.
---@param positions integer[] changed in place
---@param totals GuildSalesLedgerTotals
---@param mode string
---@param nameOf fun(item: integer): string lower-case name, asked only for the "name" order and for ties
function QueryUtils.SortItems(positions, totals, mode, nameOf)
    if mode == "name" then
        local names = {}
        for _, item in ipairs(positions) do
            names[item] = nameOf(item)
        end
        table.sort(positions, function(a, b)
            if names[a] ~= names[b] then
                return names[a] < names[b]
            end
            return a < b
        end)
        return
    end
    local figures = {}
    for _, item in ipairs(positions) do
        figures[item] = QueryUtils.ItemFigure(mode, totals, item)
    end
    local lowestFirst = mode == "cheapest"
    table.sort(positions, function(a, b)
        if figures[a] ~= figures[b] then
            if lowestFirst then
                return figures[a] < figures[b]
            end
            return figures[a] > figures[b]
        end
        return a < b
    end)
end

-- ---------------------------------------------------------------- the best single sales

---Orders for the sale rows.
QueryUtils.SALE_SORTS = { "newest", "price", "unitHigh", "unitLow", "quantity" }

---@param mode string a member of SALE_SORTS
---@return fun(quantity: integer, price: integer, time: integer): number a sale's rank; higher comes first
function QueryUtils.SaleRank(mode)
    if mode == "price" then
        return function(_quantity, price) return price end
    elseif mode == "unitHigh" then
        return function(quantity, price) return price / quantity end
    elseif mode == "unitLow" then
        return function(quantity, price) return -(price / quantity) end
    elseif mode == "quantity" then
        return function(quantity) return quantity end
    end
    return function(_quantity, _price, time) return time end
end

---@param limit integer how many sales to keep
---@return table top { rows, limit, floor, total, units, gold }
function QueryUtils.NewTop(limit)
    return { rows = {}, limit = limit, floor = nil, total = 0, units = 0, gold = 0 }
end

local function HigherRank(a, b)
    if a[7] ~= b[7] then
        return a[7] > b[7]
    end
    if a[4] ~= b[4] then
        return a[4] > b[4]
    end
    return a[1] < b[1]
end

---Sort what is held and cut it back to the limit.
---@param top table
---@return GuildSalesLedgerSale[] rows best first
function QueryUtils.SettleTop(top)
    local rows = top.rows
    table.sort(rows, HigherRank)
    for i = #rows, top.limit + 1, -1 do
        rows[i] = nil
    end
    if #rows >= top.limit then
        top.floor = rows[#rows][7]
    end
    return rows
end

---Read a block's sales into the top list; every matching sale is counted, only the best are kept.
---@param top table
---@param block string
---@param guildId integer
---@param since integer seconds since 1970
---@param rankOf fun(quantity: integer, price: integer, time: integer): number
---@param wantedItem integer|nil only this item, where given
---@param allowed table<integer, boolean>|nil only these items, where given
---@param t0 integer|nil a scan's t0 where the block holds its listings in the packed form (QueryUtils.NextBlock's cursor.t0)
---@param cursor table|nil QueryUtils.NextBlock's: where it says the block holds lines, each line is a row
function QueryUtils.AddSalesBlock(top, block, guildId, since, rankOf, wantedItem, allowed, t0, cursor)
    local rows = top.rows
    if cursor and cursor.span then
        -- A line (the sales of an item at one guild over a day or a week, folded: StoreActions) is
        -- a row after the single sales (D3.7 of the storage rework): its units, its gold, and its
        -- time the middle of the stretch it holds, so it sorts by time among the oldest; by price
        -- as its average sale, by price for one as its average for one. Counted in the period by
        -- the share of its stretch inside it; shown whole wherever any of it lies inside.
        local from, to = cursor.from, cursor.to
        local share = StoreUtils.Share(from, to, since)
        local at = math.floor((from + to) / 2)
        StoreUtils.EachLine(block, function(item, sales, units, gold)
            if share > 0 and units > 0 and sales > 0 and (not wantedItem or item == wantedItem) and (not allowed or allowed[item]) then
                top.total = top.total + sales * share
                top.units = top.units + units * share
                top.gold = top.gold + gold * share
                local rank = rankOf(units / sales, gold / sales, at)
                if not (top.floor and rank <= top.floor) then
                    rows[#rows + 1] = { item, units, gold, at, 0, guildId, rank, line = { sales = sales, units = units, gold = gold, from = from, to = to, span = cursor.span } }
                    if #rows >= 2 * top.limit then
                        QueryUtils.SettleTop(top)
                    end
                end
            end
        end)
        return
    end
    EachSale(block, function(item, quantity, price, time, flag)
        if time >= since and quantity > 0 and (not wantedItem or item == wantedItem) and (not allowed or allowed[item]) then
            top.total = top.total + 1
            top.units = top.units + quantity
            top.gold = top.gold + price
            local rank = rankOf(quantity, price, time)
            if not (top.floor and rank <= top.floor) then
                rows[#rows + 1] = { item, quantity, price, time, flag, guildId, rank }
                if #rows >= 2 * top.limit then
                    QueryUtils.SettleTop(top)
                end
            end
        end
    end, t0)
end

-- ---------------------------------------------------------------- names

---A word with a minus before it ("-wrath") shuts out the names that hold it; the others have to
---be in the name. The words are kept as typed, minus and all: NameMatches and WordPatterns read it.
---@param word string
---@return string|nil what a name must not hold; nil where the word is one a name has to hold
local function Barred(word)
    if #word > 1 and string.sub(word, 1, 1) == "-" then
        return string.sub(word, 2)
    end
    return nil
end

---@param text string|nil what the player typed
---@return string[]|nil words lower case; nil where there is nothing to search for
function QueryUtils.SearchWords(text)
    local words = {}
    for word in string.gmatch(string.lower(text or ""), "%S+") do
        words[#words + 1] = word
    end
    if #words == 0 then
        return nil
    end
    return words
end

---@param lowerName string
---@param words string[]
---@return boolean every word is somewhere in the name, and none of the words with a minus before them
function QueryUtils.NameMatches(lowerName, words)
    for _, word in ipairs(words) do
        local barred = Barred(word)
        if barred then
            if string.find(lowerName, barred, 1, true) then
                return false
            end
        elseif not string.find(lowerName, word, 1, true) then
            return false
        end
    end
    return true
end

---A pattern per word that finds it in whatever case, so a name is searched as it stands: a
---lower-case copy of every name of an item list is a megabyte of strings a search.
---@param words string[] lower case
---@return string[] patterns with `barred[index]` true for a word a name must not hold
function QueryUtils.WordPatterns(words)
    local patterns = { barred = {} }
    for index, word in ipairs(words) do
        local barred = Barred(word)
        patterns.barred[index] = barred ~= nil
        patterns[index] = (string.gsub(barred or word, ".", function(character)
            if string.find(character, "%a") then
                return "[" .. string.lower(character) .. string.upper(character) .. "]"
            elseif string.find(character, "%p") then
                return "%" .. character
            end
            return character
        end))
    end
    return patterns
end

---@param text string an entry of an item list, "key;quality;name"
---@param patterns string[] QueryUtils.WordPatterns'
---@return boolean every word is somewhere in the name
function QueryUtils.ItemMatches(text, patterns)
    local first = string.find(text, ";", 1, true)
    local second = first and string.find(text, ";", first + 1, true)
    if not second then
        return false
    end
    local barred = patterns.barred
    for index, pattern in ipairs(patterns) do
        local found = string.find(text, pattern, second + 1) ~= nil
        if found == (barred ~= nil and barred[index] == true) then
            return false
        end
    end
    return true
end

---@param items string[] the item list
---@param words string[] lower case
---@return table<integer, boolean> allowed positions of the items whose name holds every word
---@return integer matches
function QueryUtils.MatchingItems(items, words)
    local allowed, matches = {}, 0
    local patterns = QueryUtils.WordPatterns(words)
    for position, text in ipairs(items) do
        if QueryUtils.ItemMatches(text, patterns) then
            allowed[position] = true
            matches = matches + 1
        end
    end
    return allowed, matches
end

-- ---------------------------------------------------------------- figures as text

---@param n number
---@return string the whole number with thousands separators
function QueryUtils.Number(n)
    local s = string.format("%.0f", math.floor((tonumber(n) or 0) + 0.5))
    local sign, digits = string.match(s, "^(%-?)(%d+)$")
    if not digits then
        return s
    end
    local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
    if string.sub(out, 1, 1) == "," then
        out = string.sub(out, 2)
    end
    return sign .. out
end

---@param n number a price for one
---@return string whole above 100, else with one decimal where it has one
function QueryUtils.Each(n)
    n = tonumber(n) or 0
    if n >= 100 or n == math.floor(n) then
        return QueryUtils.Number(n)
    end
    return string.format("%.1f", n)
end

-- THE one formatter of gold for every number of gold the add-on's tables and its tooltip lines
-- show (2026-12-06, part D; the user, 2026-12-06: "All the numbers should use the K symbol or the
-- M symbol rather than having comma 000 or whatever"). Under 1,000 as a price for one is (whole
-- from 100, one decimal below where it has one); from 1,000 with K and from 1,000,000 with M, three
-- significant figures, trailing zeros dropped: 867, 1.22K, 12.5K, 125K, 1.25M, 50K.
-- How it rounds: the size alone (the sign is put back after), to the nearest step of the last
-- figure shown, a half away from zero (1,005 is 1.01K, -1,005 is -1.01K; 100.5 is 101). So a loss
-- is shown as large as it is or larger, never as less of one, and never as a gain: the sign is
-- the figure's own, and a figure that rounds to nothing reads "0" (-0.04 is 0). A figure that
-- rounds up to the next unit takes it: 999,500 is 1M, not 1000K; 999,499 is 999K; 999.5 is 1K.
-- Past a thousand million there is no letter beyond M: 999,999,999 is 1000M (whole millions).
-- The Create Listing screen, where a price is set to the coin, keeps exact figures (QueryUtils.Number).
local GOLD_UNITS = { { 1000000, "M" }, { 1000, "K" } }

---@param n number|nil gold (nil reads as 0)
---@return string "867", "1.22K", "12.5K", "1M", "-3K", "0.4"
function QueryUtils.Gold(n)
    n = tonumber(n) or 0
    local size = math.abs(n)
    local sign = n < 0 and "-" or ""
    local text
    if size < 999.5 then
        if size >= 99.95 or size == math.floor(size) then
            text = string.format("%d", math.floor(size + 0.5))
        else
            text = string.format("%.1f", math.floor(size * 10 + 0.5) / 10)
        end
    else
        local unit, letter = 1000, "K"
        for _, each in ipairs(GOLD_UNITS) do
            if size >= each[1] then
                unit, letter = each[1], each[2]
                break
            end
        end
        -- The step of the third significant figure in this unit: 10 gold for 1.23K, 100 for 12.3K.
        local value = size / unit
        local decimals = value < 10 and 2 or value < 100 and 1 or 0
        local step = unit / 10 ^ decimals
        local steps = math.floor(size / step + 0.5)
        if steps * step >= 1000 * unit and unit < GOLD_UNITS[1][1] then
            unit, letter, decimals = GOLD_UNITS[1][1], GOLD_UNITS[1][2], 2      -- 999,500: 1M
        end
        text = string.format("%." .. decimals .. "f", steps * step / unit) .. letter
    end
    -- Trailing zeros dropped: 1.20K is 1.2K, 50.0K is 50K, 3.0 is 3.
    text = string.gsub(text, "(%.%d-)0+(%a?)$", "%1%2")
    text = string.gsub(text, "%.(%a?)$", "%1")
    if text == "0" then
        return "0"
    end
    return sign .. text
end

---The signed form, for a profit: whole gold (its size rounded a half away from zero, as above),
---a gain with +, a loss with -, nothing either way 0. A profit is of a whole listing, so it has no
---decimal: 0.4 and -0.4 read 0, -0.5 reads -1.
---@param n number|nil
---@return string "+12K", "-3K", "0"
function QueryUtils.SignedGold(n)
    n = tonumber(n) or 0
    local whole = n < 0 and -math.floor(-n + 0.5) or math.floor(n + 0.5)
    local text = QueryUtils.Gold(whole)
    if text ~= "0" and whole > 0 then
        return "+" .. text
    end
    return text
end

-- (QueryUtils.Short, a second short form of gold ("12k", "1000k" for 999,500), went with its last callers, the old
-- views' narrow rows: gsl-close, 2026-12-07. Gold is written by QueryUtils.Gold alone.)

-- ---------------------------------------------------------------- one writer a kind of figure (gsl-same, 2026-12-07)
-- The owner, 2026-12-07: "When it comes to the polish stuff, I also think there should be a focus on consistency:
-- pretty much looking for where values surface in different places, making sure all the values are correct and the
-- same everywhere." So each kind of figure has ONE writer here, and every surface calls it: gold (QueryUtils.Gold,
-- SignedGold, above; the Create Listing screen alone keeps exact gold, since a price is typed there), a stack (Stack),
-- a percent (Percent, Against), a span of time (Ago, Span, Left), a count of sales against units (Sold). Through
-- 0.39.0 a stack was written six ways ("500 (20)", "500 x 20", "500 x20", "stack of 20", "20 x Rosin", "for x20 (500
-- each)"), a percent two ("3.1% below", "20% under"; -12.5 as "-12%" beside a gold loss of 12.5 as "-13"), time left
-- two ("20 d left", "with 12 days left to run"), and "sold" counted units where "sales" counted sales.
-- A writer changes how a figure is WRITTEN, never what it is; each is called where the words were made before.

---A stack: the price for one, then how many in brackets, as the Market's Price cell has had it ("500 (20)"). One
---alone, or a count not known, is the price by itself. The price comes as text, so the caller says how its gold is
---written (QueryUtils.Gold everywhere; exact on the Create Listing screen) and whether it is coloured. Brackets after
---a price mean a count of the item and nothing else: a number of LISTINGS is written in words ("2 listings").
---@param price string the price for one, as written
---@param count number|nil how many the stack holds
---@return string "500 (20)", "500"
function QueryUtils.Stack(price, count)
    count = tonumber(count)
    if count and count > 1 then
        return price .. " (" .. QueryUtils.Number(count) .. ")"
    end
    return price
end

---A figure rounded whole, a half away from zero: the one rounding of gold (QueryUtils.Gold) and of a percent, so a
---loss is never shown as less of one. -12.5 is -13, 12.5 is 13, -0.4 is 0.
---@param n number
---@return number
function QueryUtils.Round(n)
    if n < 0 then
        local whole = math.floor(-n + 0.5)
        return whole == 0 and 0 or -whole
    end
    return math.floor(n + 0.5)
end

---A percent: whole, its size rounded a half away from zero as gold's is (QueryUtils.Gold), so a loss of 12.5%
---reads -13% beside a loss of 12.5 gold that reads -13 (through 0.39.0: -12%, the two rounding opposite ways).
---What rounds to nothing reads 0% with no sign.
---@param value number|nil
---@return string "15%", "-13%", "0%"; "" for nothing
function QueryUtils.Percent(value)
    value = tonumber(value)
    if not value then
        return ""
    end
    return QueryUtils.Number(QueryUtils.Round(value)) .. "%"
end

---A price against another: how far under or over it, by the one percent writer and one pair of words (through
---0.39.0 the Create Listing screen said "3.1% below" and "above", a tooltip "20% under" and "over").
---@param price number
---@param base number|nil what it is set against
---@return string|nil "20% under", "3% over", "level"; nil with nothing to set it against
function QueryUtils.Against(price, base)
    if type(base) ~= "number" or base <= 0 then
        return nil
    end
    local percent = (price - base) / base * 100
    local whole = math.abs(QueryUtils.Round(percent))
    if whole == 0 then
        return "level"
    end
    return QueryUtils.Number(whole) .. "% " .. (percent > 0 and "over" or "under")
end

---A span of time as a table's cell has it: the figure and its unit's letter together, no space and no word ("now",
---"5m", "3h", "2d"). James, 2026-12-08 about 17:53: "The format for that stuff should always be like 2d and 1h no
---space and no words typed out". (Through 0.54.4: "just now", "5 min", "3 h", "2 d".)
---Every span the add-on writes is cut here: under a minute "just now", minutes to an hour, hours to two days, then
---days. (Through 0.39.0 each cell cut " ago" off Ago's words itself, in eight places.)
---@param seconds number|nil
---@return string
function QueryUtils.Span(seconds)
    seconds = math.max(0, tonumber(seconds) or 0)
    if seconds < 60 then
        return "now"
    elseif seconds < 3600 then
        return string.format("%dm", math.floor(seconds / 60))
    elseif seconds < 2 * 86400 then
        return string.format("%dh", math.floor(seconds / 3600))
    end
    return string.format("%dd", math.floor(seconds / 86400))
end

---A span of days with its hours beside them where it is two days or more ("3 d 4 h", "12 d"); Span's own words below
---two days ("5 h", "40 min"). For how long a listing was up before it sold (gsl-trades round 2, the plan's E9; the
---owner, 2026-12-07: "you might be able to piece together how long it took to sell, approximately"), where Span's
---whole days alone would drop up to a day of it.
---@param seconds number|nil
---@return string
function QueryUtils.SpanHours(seconds)
    seconds = math.max(0, tonumber(seconds) or 0)
    if seconds < 2 * 86400 then
        return QueryUtils.Span(seconds)
    end
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds - days * 86400) / 3600)
    return hours > 0 and string.format("%dd %dh", days, hours) or string.format("%dd", days)
end

---@param seconds number
---@return string how long ago, in a line of words: "just now", "5 min ago", "3 h ago", "2 d ago"
function QueryUtils.Ago(seconds)
    local span = QueryUtils.Span(seconds)
    if span == "now" then
        return "just now"       -- (a line of words keeps its words; a cell says "now")
    end
    return span .. " ago"
end

---Time that remains, by the same steps: "20 d left", "36 h left", "5 min left"; under a minute "under 1 min left"
---(through 0.39.0 a listing's tooltip said "0 min left"), and nothing left "none left".
---@param seconds number|nil
---@return string
function QueryUtils.Left(seconds)
    seconds = tonumber(seconds) or 0
    if seconds <= 0 then
        return "none left"
    elseif seconds < 60 then
        return "under 1m left"
    end
    return QueryUtils.Span(seconds) .. " left"
end

---A count of sales against units: "sales" always counts sales and "units" always counts units (through 0.39.0 an
---item's card said "2,340 sold" of units under the name Sales, where a listing's tooltip said "(12 sales)").
---@param sales number|nil how many sales (whole or a fraction); nil: not counted
---@param units number|nil how many of the item; nil: not counted
---@return string "12 sales, 2,340 units", "1 sale, 1 unit", "9,800 units", "3 sales"; "" with neither
function QueryUtils.Sold(sales, units)
    -- A stretch's counts can be fractions (a folded line of sales counts by the share of its span inside the
    -- stretch, QueryUtils.AddLine): so one or many goes by the figure as WRITTEN ("1 sale", never "1 sales" of 1.2),
    -- and sales that round to none beside units that do not are left out ("2 units", never "0 sales, 2 units").
    local salesText = sales and QueryUtils.Number(sales) or nil
    local unitsText = units and QueryUtils.Number(units) or nil
    local words
    if salesText and not (salesText == "0" and unitsText and unitsText ~= "0") then
        words = salesText .. (salesText == "1" and " sale" or " sales")
    end
    if unitsText then
        local text = unitsText .. (unitsText == "1" and " unit" or " units")
        words = words and (words .. ", " .. text) or text
    end
    return words or ""
end

---A line's span (a day's or a week's, of the listings that went or of the sales: their folded
---lines) in the words an item's Sales view gives a date in its Sold column (QueryUtils.Ago):
---"day 6 d", "week 20 d to 13 d".
---@param from integer the span's start
---@param to integer its end
---@param now integer
---@return string
function QueryUtils.SpanWords(from, to, now)
    local function Short(time)
        return QueryUtils.Span(now - time)
    end
    if to - from <= 86400 then
        return "day " .. Short(from)
    end
    return "week " .. Short(from) .. " to " .. Short(math.min(to, now))
end

GSL.QueryUtils = QueryUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("QueryUtils")
end
