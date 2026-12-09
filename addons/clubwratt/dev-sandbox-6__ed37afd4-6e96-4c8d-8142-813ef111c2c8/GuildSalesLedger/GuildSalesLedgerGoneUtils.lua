-- GuildSalesLedgerGoneUtils.lua: what a scan of a trader no longer finds of the scan before it (pure).
--
-- A listing runs 30 days. One that an earlier scan held, that a later whole scan of the same
-- store does not hold, and that had time left to run when the later scan was made, was bought or
-- taken down in between: the game says which to nobody but the guild's members. That it went, and
-- what it asked, is the evidence the ledger keeps of the stores whose history it cannot read.
--
-- A listing whose time ran out between the two scans is not kept: it may have sold or run out,
-- and nothing tells the two apart (the user, 2026-12-05). It is counted, so a comparison says how
-- much of the store it could not judge.
--
-- What is kept is the evidence, one record a listing, not a figure worked out of it:
--   "id:subtype:level:instance,stack,price,gone,kind,window,left;"
--     the item's key as the link gives it (a set piece's every trait apart), the stack, the gold
--     asked for the stack, when the scan that missed it ended (seconds since StoreUtils.EPOCH),
--     what was seen of its going (KIND), the hours between the two scans (it went somewhere in
--     them) and the hours it still had to run.
-- A record stands by itself: it names its item by key, not by a place in a list, so it reads the
-- same years on and on another player's console, and no list has to be kept in step with it. A
-- figure (what an item goes for, how fast) is worked out from the records when it is asked for,
-- with whatever weights are then thought right; a figure kept in their place could not be worked
-- out again. Records are held as blocks of text, as sales are (StoreUtils.Pack).
--
-- A comparison is kept too, one line a rescan, so a rate has what it is a rate of:
--   "gone,window,before,stayed,went,lapsed,new,flags"
--
-- The packed form (the storage rework, the design study's step 3; the user, 2026-12-06 15:20: "I
-- think our main priority is going to be the memory usage, which means some sort of optimizations
-- with the database and compressing old data"). Through 0.32.0 a record was the text above, about
-- 44 bytes. From the storage rework a record is 18 bytes of StoreUtils' 90 digits, read by position:
--   item place (3) stack (2) price of the stack (5) gone at, hours since EPOCH (3) kind (1) window hours (2) hours left (2)
-- 100 to a block of 1,800 bytes. The item is named by its place in the one item list (world.dict,
-- StoreActions), as a scan's listings are: the record no longer stands by itself, so a place a
-- gone listing names is never freed nor given to another item while it is named (Gone.Names, which
-- Store.FreePlace asks). A trader's record in this form carries v = 2; one saved before carries no
-- mark and is read as it is, and where such a trader takes a new going its earlier records are
-- kept as they are beside the new ones as `old` (today's form), never converted. The
-- time of a going is kept to the hour it lies in (never later than it was seen). A value past its
-- field's limit is kept at the limit, or the record refused, and said: never wrapped.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local QueryUtils = GSL.QueryUtils

local GoneUtils = {}

-- The form the records are kept in. A reader of a later form reads this one too.
GoneUtils.VERSION = 1

-- The packed form: a record's width, records a block, and each field's limit.
GoneUtils.SIZE = 18
GoneUtils.PER_BLOCK = 100
local B1, B2, B3, B4 = 90, 8100, 729000, 65610000
GoneUtils.LIMITS = { place = B3 - 1, stack = B2 - 1, price = B4 * 90 - 1, hours = B3 - 1, window = B2 - 1, left = B2 - 1, goings = B2 - 1, sales = B2 - 1, middle = B3 * B3 - 1 }
-- A line: what went of an item in a day or a week, folded out of the single records (the user,
-- 2026-12-06 15:44: "if it's older than 3 days or there are already 100 listings, we can drop the
-- rest and archive them"):
--   item place (3) goings that count for pace (2) likely sales (2) their middle price for one, hundredths (6)
--   likely sales at busy traders (2)
-- 15 bytes, 120 to a block of 1,800. The last count is of the likely sales that went from a trader
-- that was among the busiest third of the traders rescanned when the line was folded
-- (FinderUtils.BusyLine over FinderUtils.Traffic): a line is of every trader together, so which of
-- its sales were at a busy one cannot be told later (the user, 2026-12-06 about 21:25: "If it is a
-- high-traffic city, that's pretty much where sales matter the most: how quickly does it sell in a
-- high-traffic area?"; the demand study, reports/study-demand/report.md, its plan's step 1).
-- Nothing reads it yet. (13 bytes, 138 to a block of 1,794, on the storage rework's own branch,
-- before any line was saved on a console.)
GoneUtils.LINE_SIZE = 15
GoneUtils.LINES_PER_BLOCK = 120
-- Single while this young and among an item's newest CAP over all traders; lines a day to
-- DAY_LINE_DAYS, then a week, kept to KEEP_DAYS (the user, 2026-12-06 15:20: "I think 90d, 30d,
-- 2w, week, and 3 days make sense for tallies").
GoneUtils.SINGLE_DAYS = 3
GoneUtils.CAP = 100
GoneUtils.DAY_LINE_DAYS = 14
GoneUtils.KEEP_DAYS = 90
GoneUtils.DAY = 86400
GoneUtils.WEEK = 7 * 86400
local HOUR = 3600
local byte, char, floor = string.byte, string.char, math.floor

-- What was seen of a listing's going. It is what was seen, not a verdict: how much each counts
-- toward "sold" is the reader's to weigh.
--   1  the player bought it (known, from the purchase itself)
--   2  gone, with no cheaper listing of the item left standing in that store
--   3  gone, while a cheaper listing of the item stayed (a buyer takes the cheapest first)
--   4  gone, and its seller has the item up in a listing that is new (taken down and priced anew, or sold and stocked again)
--   5  both 3 and 4
--   6 to 9  as 2 to 5, found missing by a search of a part of the store (SearchActions), not by a
--           whole scan: the listing should have been among the search's results and was not
GoneUtils.KIND_BOUGHT = 1
local KIND_GONE = 2
local BIT_CHEAPER_STAYED = 1
local BIT_REPOSTED = 2
local BIT_SEARCH = 4

-- Two readings of one listing's end agree to within this: the game gives the time left, and the
-- end is worked out from the clock when the page was read.
GoneUtils.TOLERANCE_S = 3600
-- Where more listings agree in all but their end than agree in their end as well, the ends are
-- not to be gone by, and a listing is matched without them.
local TIMES_OFF_MIN = 20

-- Comparisons kept per trader, the newest last.
GoneUtils.MAX_COMPARISONS = 40
-- What the records may take of add-on memory in all; the oldest block goes first. A round of 36
-- stores turning over once in a listing's 30 days would be some 190,000 listings gone, about
-- 45 bytes each; this is half of that, to be set by what the first rounds measure.
GoneUtils.MAX_BYTES = 4 * 1024 * 1024

local FLAG_OLD_PARTIAL = 1  -- the earlier scan stopped early: "new" counts what it had not read as well
local FLAG_SEAM = 2         -- one of the scans was taken up again mid-store: a listing near the seam can be missed or held twice
local FLAG_TIMES_OFF = 4    -- listings were matched without their ends

---@param cheaperStayed boolean a cheaper listing of the item stayed in the store
---@param reposted boolean the seller has the item up in a listing that is new
---@param bySearch boolean|nil a search found it missing, not a whole scan
---@return integer kind
function GoneUtils.Kind(cheaperStayed, reposted, bySearch)
    return KIND_GONE + (cheaperStayed and BIT_CHEAPER_STAYED or 0) + (reposted and BIT_REPOSTED or 0) + (bySearch and BIT_SEARCH or 0)
end

---@param kind integer
---@return boolean bought the player bought it
---@return boolean cheaperStayed
---@return boolean reposted
---@return boolean bySearch
function GoneUtils.ReadKind(kind)
    if kind == GoneUtils.KIND_BOUGHT then
        return true, false, false, false
    end
    local bits = kind - KIND_GONE
    return false, bits % 2 == BIT_CHEAPER_STAYED, math.floor(bits / BIT_REPOSTED) % 2 == 1, bits >= BIT_SEARCH
end

---A listing that went, in a word, for a row among an item's sales: beside its trader on the Sales pages.
-- (gsl-pages, 2026-12-07: "sold or removed" for "gone", the owner having found the Sales qualifiers confusing,
-- 2026-12-05/06; he was told the word would be renamed and did not object. Through 0.37.2 "gone".)
-- The kind's name inside the add-on (KIND_GONE, `gone` fields) stays.
---@param kind integer KIND
---@return string "sold or removed", "you bought", "relisted"
function GoneUtils.Word(kind)
    local bought, _cheaperStayed, reposted = GoneUtils.ReadKind(kind)
    return bought and "you bought" or reposted and "relisted" or "sold or removed"
end

-- What the listings that went say an item sells for (0.31.0; the user, 2026-12-06: "Shouldnt
-- disappearing listings contribute to fair price ... I'm fortunate to be in some high volume
-- trader guilds but some people arent and would only know current listings by running around
-- everywhere", and "I think we should use the middle standard deviation of sales when
-- contributing that way, just the middle 65% or whatever. I see what youre saying about low
-- prices selling but those are equally misplaced prices most likely").
--   Counted: a listing that went with time left, at a trader of another guild than the player's,
--     whose seller did not put the item up anew (taken down and priced again, most likely) and
--     with no cheaper listing of the item left standing there (a buyer takes the cheapest
--     first). Not what the player bought himself: he picks the bargains.
--   Over SALE_DAYS, from MIN_SALES of them (as the guilds' own sales count from three).
--   The figure: the prices for one in order, TRIM of them off each end, the mean of the rest.
GoneUtils.SALE_DAYS = 30
GoneUtils.MIN_SALES = 3
GoneUtils.TRIM = 0.175      -- off each end: the middle 65% is what counts

---@param kind integer what was seen of a listing's going
---@return boolean it probably sold
function GoneUtils.LikelySale(kind)
    local bought, cheaperStayed, reposted = GoneUtils.ReadKind(kind)
    return not bought and not cheaperStayed and not reposted
end

---The middle of some prices: TRIM of them off each end, the mean of the rest.
---@param prices number[] put in order here
---@return number|nil nil where there are fewer than MIN_SALES
function GoneUtils.Middle(prices)
    local count = #prices
    if count < GoneUtils.MIN_SALES then
        return nil
    end
    table.sort(prices)
    local cut = math.min(math.floor(count * GoneUtils.TRIM + 0.5), math.floor((count - 1) / 2))
    local sum = 0
    for index = cut + 1, count - cut do
        sum = sum + prices[index]
    end
    return sum / (count - 2 * cut)
end

---What the listings that went say items sell for, gathered a record at a time and worked out at the end.
---@param since integer seconds since 1970: goings before it do not count
---@return table gathering
function GoneUtils.NewFigures(since)
    return { since = since, prices = {} }
end

---@param gathering table GoneUtils.NewFigures'
---@param key string
---@param stack integer
---@param price integer gold for the stack
---@param goneAt integer
---@param kind integer
---@return boolean|nil counted it counts as a sale (GoneUtils.CountsAsSale): the figure takes it
function GoneUtils.AddFigure(gathering, key, stack, price, goneAt, kind)
    if not GoneUtils.CountsAsSale(gathering.since, stack, price, goneAt, kind) then
        return
    end
    local prices = gathering.prices[key]
    if not prices then
        prices = {}
        gathering.prices[key] = prices
    end
    prices[#prices + 1] = price / stack
    return true
end

---A listing that went counts as a sale (gsl-miss, 2026-12-06): it probably sold (LikelySale) and went
---in the stretch the gone figure counts (`since`: SALE_DAYS back). One test for the gone figure and
---for the confidence figure's sales, the index's and an item's own read alike (FinderUtils.SoldOf);
---the caller passes only the traders of other guilds than the player's.
---@return boolean
function GoneUtils.CountsAsSale(since, stack, price, goneAt, kind)
    return goneAt >= since and stack >= 1 and price > 0 and GoneUtils.LikelySale(kind)
end

---@param gathering table
---@return table<string, number> figures by item key: only the items with MIN_SALES or more
function GoneUtils.EndFigures(gathering)
    local figures = {}
    for key, prices in pairs(gathering.prices) do
        figures[key] = GoneUtils.Middle(prices)
    end
    return figures
end

-- ---------------------------------------------------------------- the window a listing went in (gsl-scansview)
-- James, 2026-12-08, of a listing he had last seen 12 hours before and then found sold: "the history for it on the sale
-- said that it had happened 51 minutes ago. I don't know how we would have known that or determined that, because the
-- last time I had seen it was 12 hours ago ... I'm not a member of that guild." All a gone record knows is that the
-- listing went between the two looks: its `windowHours` (the hours between them) before the hour it was found gone in
-- (its time, the start of that hour). So every surface that says when one went says that window, from the record's own
-- figures; a purchase of his (kind bought) and his guilds' sales, whose moments are known, read as before.

-- The ends are the record's own bounds, never narrower than what it knows (review R2, S2): its time is the start of
-- the hour it was found gone in, so it was found up to an hour later (the near end is an hour nearer, never under
-- now); a whole scan's window is rounded up to the hour (GoneUtils.Compare), a search's down (GoneActions' Went), so a
-- search's far end is an hour further; the near end is said rounded down and the far end rounded up.

---@param seconds number
---@return integer|nil the figure of QueryUtils.Span's words (rounded down); nil for "just now"
---@return string|nil its unit, "min", "h" or "d"
local function SpanParts(seconds)
    local figure, unit = string.match(QueryUtils.Span(seconds), "^(%d+)(%a+)$")
    return tonumber(figure), unit
end

---@param seconds number
---@return integer the figure in Span's unit for that length, rounded up
---@return string the unit, "min", "h" or "d"
local function SpanUp(seconds)
    if seconds <= 3600 then
        return math.max(1, math.ceil(seconds / 60)), "m"
    elseif seconds <= 2 * 86400 then
        return math.ceil(seconds / 3600), "h"
    end
    return math.ceil(seconds / 86400), "d"
end

---@param goneAt integer the record's time: the start of the hour it was found gone in, seconds since 1970
---@param windowHours number the record's hours between the two looks
---@param bySearch boolean|nil a search found it gone (its window rounded down)
---@param now integer
---@return number near how long ago it went, at the least (seconds)
---@return number far how long ago it went, at the most (seconds)
local function Ends(goneAt, windowHours, bySearch, now)
    local near = math.max(0, now - goneAt - 3600)
    local far = math.max(0, now - goneAt) + (math.max(1, windowHours or 0) + (bySearch and 1 or 0)) * 3600
    return near, far
end

---One end of a window as a cell says it: the figure and its unit's letter together, "2m", "5h", "9d", "3w". Days are
---said as weeks from two weeks on, and where they are whole weeks ("1w"); the near end's weeks rounded down, the far
---end's up, as the ends themselves are.
---@param figure integer
---@param unit string "min", "h" or "d" (SpanParts', SpanUp's)
---@param up boolean the far end: weeks rounded up
---@return string
local function EndOf(figure, unit, up)
    if unit == "d" and figure > 0 and (figure >= 14 or figure % 7 == 0) then
        return string.format("%dw", up and math.ceil(figure / 7) or math.floor(figure / 7))
    end
    return string.format("%d%s", figure, unit)
end

---Two ends as a cell says them, each with its own unit and no space: "2m-5h", "2h-15h", "47h-4d", "2d-1w"; a near end
---under a minute is "0m". James, 2026-12-08 about 17:45: "I like the idea of having a range, but it should use a
---consistent format like 2m-5h or 2d-1w, dont need spaces or typed out words". (Through 0.54.4: "2-15 h",
---"51 min-13 h", the unit said once where both ends shared it.)
---@param near number seconds
---@param far number seconds
---@return string
local function CellOf(near, far)
    local lo, loUnit = SpanParts(near)
    local hi, hiUnit = SpanUp(far)
    return EndOf(lo or 0, loUnit or "m", false) .. "-" .. EndOf(hi, hiUnit, true)
end

---The window in words, for the words beside a row: "between 2 h and 15 h ago"; "in the last 13 h" where it may have
---gone up to now.
---@param goneAt integer when it was found gone (the start of that hour), seconds since 1970
---@param windowHours number the hours between the two looks
---@param now integer
---@param bySearch boolean|nil a search found it gone
---@return string
function GoneUtils.WindowWords(goneAt, windowHours, now, bySearch)
    local near, far = Ends(goneAt, windowHours, bySearch, now)
    local hi, hiUnit = SpanUp(far)
    if not SpanParts(near) then
        return string.format("in the last %d%s", hi, hiUnit)
    end
    return string.format("between %s and %d%s ago", QueryUtils.Span(near), hi, hiUnit)
end

---The window in a table's cell: "0m-13h", "2h-15h", "47h-4d" (CellOf).
---@param goneAt integer
---@param windowHours number
---@param now integer
---@param bySearch boolean|nil
---@return string
function GoneUtils.WindowCell(goneAt, windowHours, now, bySearch)
    return CellOf(Ends(goneAt, windowHours, bySearch, now))
end

---When an item's Sales page says a row went (Finder.GoneSales' rows): a listing found gone, its window; a folded line
---of goings, its span; nil for his own purchase and for his guilds' sales, whose moments are known and read as before.
---@param sale table a row of the Sales page
---@param now integer
---@return string|nil
function GoneUtils.WhenCell(sale, now)
    if not sale.gone then
        return nil
    end
    if sale.line then
        -- (A folded line's span is its own: from and to, no hour of finding to allow for.)
        local to = math.min(sale.to or now, now)
        return CellOf(math.max(0, now - to), math.max(0, now - math.min(sale.from or to, to)))
    end
    local bought, _cheaperStayed, _reposted, bySearch = GoneUtils.ReadKind(sale.gone)
    if bought then
        return nil      -- (his own purchase, at its moment)
    end
    return GoneUtils.WindowCell(sale[4] or now, sale.windowHours or 0, now, bySearch)
end

---What is known of a listing that went, for the words beside its row.
---@param row table { gone: integer KIND, windowHours: integer, leftHours: integer }
---@param traderName string
---@param now integer
---@return string
function GoneUtils.RowWords(row, traderName, now)
    now = now or GetTimeStamp()     -- (the release gate's N3: its one caller passes it; a call without it does not throw)
    if row.line then
        -- A line of what went of the item in a day or a week (folded: the single listings are not kept).
        local lines = { GSL.Fmt("Folded into one line, %s (a %s): %d listing(s) of it went at traders of other guilds than yours; %d of them likely sold.", tostring(traderName),
            row.line == "days" and "day" or "week", row.goings or 0, row.sales or 0) }
        if (row.sales or 0) > 0 then
            lines[#lines + 1] = GSL.Fmt("The middle of what those went for: %s for one.", QueryUtils.Gold(row.middle or 0))
        end
        lines[#lines + 1] = "Kept as one line: what went older than 3 days, or beyond an item's newest 100, is folded."
        return table.concat(lines, "\n")
    end
    local bought, cheaperStayed, reposted, bySearch = GoneUtils.ReadKind(row.gone)
    if bought then
        return string.format("You bought this listing at %s.", traderName)
    end
    local lines = {
        string.format("A listing at %s that %s no longer found, with %s to run: sold or taken down. The game does not say which.", traderName,
            bySearch and "a search" or "the next scan", QueryUtils.Left((row.leftHours or 0) * 3600)),      -- (gsl-close, 2026-12-07: the one writer of time left, "12 d left"; "12 days left" through 0.40.0)
        -- (The window it went in, never a moment: GoneUtils.WindowWords. Through 0.54.1 "It went within 12 h", beside a
        -- Sold cell of the found-gone hour's start alone.)
        string.format("It went %s (between the two looks).", GoneUtils.WindowWords(row[4] or 0, row.windowHours or 0, now, bySearch)),
    }
    if reposted then
        lines[#lines + 1] = "Its seller has the item up in a new listing: likely taken down and priced anew."
    end
    if cheaperStayed then
        lines[#lines + 1] = "A cheaper listing of the item stayed: a buyer takes the cheapest first."
    end
    -- (From 0.31.0 the ones that probably sold count: GoneUtils.LikelySale.)
    lines[#lines + 1] = (reposted or cheaperStayed) and "Not counted in the Fair Price." or GSL.Fmt("Counts toward the Fair Price where %d or more like it went in %s: the middle of what they went for.", GoneUtils.MIN_SALES, QueryUtils.Span(GoneUtils.SALE_DAYS * 86400))
    return table.concat(lines, "\n")
end

---A record as 0.32.0 wrote it (today's form): Compare's without a place to name items by, and the checks'.
---@param key string "id:subtype:level:instance"
---@param stack integer
---@param price integer gold for the stack
---@param goneAt integer seconds since 1970: when the scan that missed it ended (a purchase: when it was bought)
---@param kind integer
---@param windowHours integer hours between the two scans; 0 for a purchase
---@param leftHours integer hours the listing still had to run
---@return string
function GoneUtils.EncodeToday(key, stack, price, goneAt, kind, windowHours, leftHours)
    return string.format("%s,%d,%d,%d,%d,%d,%d;", key, stack, price, goneAt - StoreUtils.EPOCH, kind, windowHours, leftHours)
end

---A record in the packed form.
---@param place integer the item's place in the one item list
---@param stack integer
---@param price integer gold for the stack
---@param goneAt integer seconds since 1970: kept to the hour it lies in
---@param kind integer KIND, 1 to 9
---@param windowHours integer
---@param leftHours integer
---@return string|nil record 18 bytes; nil where the place or the kind is past what can be kept (refused)
---@return string|nil said the field past its limit: "place", "kind" (refused), "stack", "price", "gone at", "window", "left" (kept at the limit)
---@return integer value within 0 and top
---@return string|nil said the name, where the value was not
local function Clamp(value, top, name)
    value = floor(tonumber(value) or 0)
    if value > top then
        return top, name
    elseif value < 0 then
        return 0, name
    end
    return value, nil
end

function GoneUtils.Encode(place, stack, price, goneAt, kind, windowHours, leftHours)
    local L, said, why = GoneUtils.LIMITS, nil, nil
    place, kind = floor(tonumber(place) or 0), floor(tonumber(kind) or 0)
    if place < 1 or place > L.place then
        return nil, "place"
    end
    if kind < 1 or kind > 9 then
        return nil, "kind"
    end
    stack, why = Clamp(stack, L.stack, "stack")
    said = why or said
    price, why = Clamp(price, L.price, "price")
    said = why or said
    local hours
    hours, why = Clamp(((tonumber(goneAt) or 0) - StoreUtils.EPOCH) / HOUR, L.hours, "gone at")
    said = why or said
    windowHours, why = Clamp(windowHours, L.window, "window")
    said = why or said
    leftHours, why = Clamp(leftHours, L.left, "left")
    said = why or said
    local E = StoreUtils.ENCODE
    return char(E[floor(place / B2)], E[floor(place / B1) % B1], E[place % B1], E[floor(stack / B1)], E[stack % B1],
        E[floor(price / B4)], E[floor(price / B3) % B1], E[floor(price / B2) % B1], E[floor(price / B1) % B1], E[price % B1],
        E[floor(hours / B2)], E[floor(hours / B1) % B1], E[hours % B1], E[kind],
        E[floor(windowHours / B1)], E[windowHours % B1], E[floor(leftHours / B1)], E[leftHours % B1]), said
end

---Call `each(place, stack, price, goneAt, kind, windowHours, leftHours)` for every record of a packed block.
---@param block string
---@param each function
function GoneUtils.EachPacked(block, each)
    local D, EPOCH = StoreUtils.DECODE, StoreUtils.EPOCH
    for p = 1, #block - 17, 18 do
        local a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, q, r, s = byte(block, p, p + 17)
        each(D[a] * B2 + D[b] * B1 + D[c], D[d] * B1 + D[e], (((D[f] * B1 + D[g]) * B1 + D[h]) * B1 + D[i]) * B1 + D[j],
            EPOCH + (D[k] * B2 + D[l] * B1 + D[m]) * HOUR, D[n], D[o] * B1 + D[q], D[r] * B1 + D[s])
    end
end

---@param place integer
---@return string the place as a packed record begins with it (Holds)
function GoneUtils.PlaceDigits(place)
    local E = StoreUtils.ENCODE
    return char(E[floor(place / B2) % B1], E[floor(place / B1) % B1], E[place % B1])
end

---The item key of a place of the one item list, looked up once a place a reading: a table that
---fills as it is asked (false where the place holds no item).
---@return table<integer, string|false>
function GoneUtils.KeyCache()
    local dict = GSL.Store.Dict()
    return setmetatable({}, { __index = function(cache, place)
        local text = dict[place]
        local key = type(text) == "string" and StoreUtils.KeyOfItem(text) or false
        cache[place] = key
        return key
    end })
end

---The lookup for a reading of a few keys alone (one item's own read: a tooltip, an account, its count
---of known sales): the caller sets `keyOf[place] = key` for the places of its keys, and every other
---place answers false with no entry made. A KeyCache here would make a key's text for every place a
---line or a record names: some 0.7 MB a tooltip at a full store of gone listings (the fourth review
---of the storage release, S1).
---@return table<integer, string|false>
local NO_KEY = { __index = function() return false end }
function GoneUtils.KeysOnly()
    return setmetatable({}, NO_KEY)
end

---Every block of a trader's record, in whichever form: its earlier ones in today's form (`old`)
---first, then its own. Each comes with the key lookup to read it by (nil: today's form).
---@param record table|nil
---@param keyOf table|nil GoneUtils.KeyCache's, made here where nil and needed
---@return function iterator block, keys, newest, oldest, part ("old" or "own"), number
function GoneUtils.EachBlock(record, keyOf)
    local parts = {}
    if type(record) == "table" then
        if type(record.old) == "table" and type(record.old.blocks) == "table" then
            parts[#parts + 1] = record.old
        end
        parts[#parts + 1] = record
        if record.v == 2 and not keyOf then
            keyOf = GoneUtils.KeyCache()
        end
    end
    local p, k = 1, 0
    return function()
        while parts[p] do
            local part = parts[p]
            k = k + 1
            local block = part.blocks[k]
            if block then
                local packed = part == record and record.v == 2
                return block, packed and keyOf or nil, part.bn and part.bn[k], part.bo and part.bo[k], packed and "own" or (part == record and "own" or "old"), k
            end
            p, k = p + 1, 0
        end
        return nil
    end
end

---Whether a block holds a record of one of the keys: a plain search of its text, before it is
---taken apart. Taking every record of a full store apart to find one item's made 13.7 MB of
---strings and numbers a pass (found in review, 2026-12-05); this way 0.2 MB.
---@param block string
---@param keys table<string, boolean>
---@param places string[]|nil a packed block: the items' places (GoneUtils.PlaceDigits), found where a record begins
---@return boolean
function GoneUtils.Holds(block, keys, places)
    if places then
        for _, digits in ipairs(places) do
            local at = string.find(block, digits, 1, true)
            while at do
                if (at - 1) % GoneUtils.SIZE == 0 then
                    return true
                end
                at = string.find(block, digits, at + 1, true)
            end
        end
        return false
    end
    for key in pairs(keys) do
        -- (A key that ends another key is found too; Each tells them apart.)
        if string.find(block, key .. ",", 1, true) then
            return true
        end
    end
    return false
end

---Call `each(key, stack, price, goneAt, kind, windowHours, leftHours)` for every record of a block.
---@param block string
---@param each fun(key: string, stack: integer, price: integer, goneAt: integer, kind: integer, windowHours: integer, leftHours: integer, place: integer|nil)
---@param keyOf table|nil a packed block: GoneUtils.KeyCache's (the record's place is handed out last); nil: today's form
function GoneUtils.Each(block, each, keyOf)
    if keyOf then
        local D, EPOCH = StoreUtils.DECODE, StoreUtils.EPOCH
        for p = 1, #block - 17, 18 do
            local a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, q, r, s = byte(block, p, p + 17)
            local place = D[a] * B2 + D[b] * B1 + D[c]
            local key = keyOf[place]
            if key then
                each(key, D[d] * B1 + D[e], (((D[f] * B1 + D[g]) * B1 + D[h]) * B1 + D[i]) * B1 + D[j],
                    EPOCH + (D[k] * B2 + D[l] * B1 + D[m]) * HOUR, D[n], D[o] * B1 + D[q], D[r] * B1 + D[s], place)
            end
        end
        return
    end
    for key, stack, price, time, kind, window, left in string.gmatch(block, "([%-%d:]+),(%d+),(%d+),(%d+),(%d+),(%d+),(%d+);") do
        each(key, tonumber(stack), tonumber(price), tonumber(time) + StoreUtils.EPOCH, tonumber(kind), tonumber(window), tonumber(left))
    end
end

---When a listing that went counts as a sale for how fast its item sells, or nil where it does not
---(the player's own purchase, or a listing its seller put up anew). It went somewhere in the
---stretch between the two looks, so it counts from that stretch's beginning (0.28.0). One plain
---function for the Market's index and for one item's read (2026-12-06, part D), so an item's
---tooltip and its Sells column never part ways.
---@param kind integer KIND
---@param goneAt integer
---@param windowHours integer|nil
---@return integer|nil
function GoneUtils.PaceTime(kind, goneAt, windowHours)
    local bought, _cheaper, reposted = GoneUtils.ReadKind(kind)
    if bought or reposted then
        return nil
    end
    return goneAt - (windowHours or 0) * 3600
end

---@return table an empty record of what went at one trader
function GoneUtils.NewRecord(name)
    return { name = tostring(name or ""), blocks = {}, bn = {}, bo = {}, n = 0, cmp = {} }
end

---@param record any
---@return boolean it has the shape of a trader's record
function GoneUtils.Valid(record)
    return type(record) == "table" and type(record.blocks) == "table" and type(record.bn) == "table" and type(record.bo) == "table" and type(record.cmp) == "table"
end

---Every record of a trader as a table, in whichever form (tests, and readers that want them all at once).
---@param record table
---@return table[] { key, stack, price, goneAt, kind, windowHours, leftHours, place (the packed form) }
function GoneUtils.List(record)
    local list = {}
    for block, keys in GoneUtils.EachBlock(record) do
        GoneUtils.Each(block, function(key, stack, price, goneAt, kind, windowHours, leftHours, place)
            list[#list + 1] = { key = key, stack = stack, price = price, goneAt = goneAt, kind = kind, windowHours = windowHours, leftHours = leftHours, place = place }
        end, keys)
    end
    return list
end

---The same listing in the later scan, not yet matched: of that stack, price and seller.
---@param list number[]|nil the later scan's listings of the item: stack, price, seller, end, four a listing (the end negative once matched)
---@param stack integer
---@param price integer
---@param seller integer the seller's place in the later scan's seller list; 0: none named; -1: not in that scan
---@return integer|nil same where such a listing begins in the list
---@return boolean reposted the seller has some listing of the item there that is not matched
local function Unmatched(list, stack, price, seller)
    local same, reposted = nil, false
    if list and seller >= 0 then
        for at = 1, #list, 4 do
            if list[at + 3] > 0 and list[at + 2] == seller then
                reposted = seller > 0
                if not same and list[at] == stack and list[at + 1] == price then
                    same = at
                end
            end
        end
    end
    return same, reposted
end

---Compare two scans of one store: what the later no longer holds of the earlier.
---The later scan has to be the whole store: of one stopped early nothing can be said to be gone.
---The earlier may have stopped early: what it did read and the later lacks is gone all the same.
---What is matched, and so what is found gone, is as before whatever the forms of the two scans
---(by the item's key); only how a going is written differs: with `placeOf`, in the packed form by
---the item's place (an item of a scan in the packed form is its place already).
---@param old GuildSalesLedgerTrader the earlier scan
---@param new GuildSalesLedgerTrader the later scan, a whole store
---@param placeOf fun(text: string): integer|nil|nil the place of an item's text in the one item list (made there where new); nil: today's form is written (the checks' baseline)
---@return table|nil result { records: string[], times: integer[], at, windowHours, before, stayed, went, lapsed, new, flags, drift, v (2: packed), refused, said }; nil where the two cannot be compared
function GoneUtils.Compare(old, new, placeOf)
    if not new.done or (old.at or 0) <= 0 or (new.at or 0) <= old.at then
        return nil
    end
    local EachSale, KeyOfItem = StoreUtils.EachSale, StoreUtils.KeyOfItem
    local tolerance, goneAt = GoneUtils.TOLERANCE_S, new.at

    -- The later scan's listings by item key, as flat lists of numbers: a table a listing would
    -- cost ten times the memory for the seconds this runs.
    -- Either scan may be in today's form or the packed one (the storage rework): each is read by its own mark.
    local ScanUtils = GSL.ScanUtils
    local newItems, oldItems = ScanUtils.ItemsOf(new), ScanUtils.ItemsOf(old)
    local newT0, oldT0 = new.v == 2 and new.t0 or nil, old.v == 2 and old.t0 or nil
    local newKeys, byKey = {}, {}
    for _, block in ipairs(new.blocks) do
        EachSale(block, function(item, stack, price, ending, seller)
            local key = newKeys[item]
            if key == nil then
                key = KeyOfItem(newItems[item] or "") or false
                newKeys[item] = key
            end
            if key then
                local list = byKey[key]
                if not list then
                    list = {}
                    byKey[key] = list
                end
                local n = #list
                list[n + 1], list[n + 2], list[n + 3], list[n + 4] = stack, price, seller, ending
            end
        end, newT0)
    end
    local sellerPlace, oldNames = {}, {}
    ScanUtils.EachSeller(new, function(place, name)
        sellerPlace[name] = place
    end)
    -- A name as the packed text holds it (a semicolon made a comma): the two forms' names meet.
    ScanUtils.EachSeller(old, function(place, name)
        oldNames[place] = ScanUtils.PackName(name)
    end)
    if new.v ~= 2 then
        for name, place in pairs(sellerPlace) do
            sellerPlace[ScanUtils.PackName(name)] = place
        end
    end

    -- First pass: every earlier listing finds itself in the later scan (same item, stack, price,
    -- seller and end), has run out, or is left over.
    local oldKeys, sellerMap = {}, {}
    -- A scan topped up by a scan stopped early (ScanActions' TopUp; `topAt`) holds listings put up after it was read: they
    -- were not there before, so they are left out of it here, and the later scan has them new, as it would without the
    -- top-up: the comparison and the trader's traffic are a whole scan's alone (gsl-topup's rule 4; its review, R1). Put up
    -- after: `end - DURATION_S` past the scan's beginning, the test a scan's new listings are told by (ScanActions' TakePage).
    local addedAfter = type(old.topAt) == "number" and (old.t0 or old.at) or nil
    local duration = GSL.ListedUtils.DURATION_S
    local left = {}             -- the leftovers: key, stack, price, end, seller (the later scan's place), the earlier scan's item, six a listing
    local cheapest = {}         -- key -> the lowest price for one among the listings that stayed
    local before, stayed, lapsed, drift = 0, 0, 0, 0
    for _, block in ipairs(old.blocks) do
        EachSale(block, function(item, stack, price, ending, seller)
            local key = oldKeys[item]
            if key == nil then
                key = KeyOfItem(oldItems[item] or "") or false
                oldKeys[item] = key
            end
            if not key or stack < 1 or (addedAfter and ending - duration > addedAfter) then
                return
            end
            before = before + 1
            local sellerNew = 0
            if seller > 0 then
                sellerNew = sellerMap[seller]
                if not sellerNew then
                    sellerNew = sellerPlace[oldNames[seller] or ""] or -1
                    sellerMap[seller] = sellerNew
                end
            end
            local list = byKey[key]
            local best, bestApart = nil, nil
            if list and sellerNew >= 0 then
                for at = 1, #list, 4 do
                    local other = list[at + 3]
                    if other > 0 and list[at] == stack and list[at + 1] == price and list[at + 2] == sellerNew then
                        local apart = math.abs(other - ending)
                        if apart <= tolerance and (not bestApart or apart < bestApart) then
                            best, bestApart = at, apart
                        end
                    end
                end
            end
            if best then
                list[best + 3] = -list[best + 3]
                stayed = stayed + 1
                if bestApart > drift then
                    drift = bestApart
                end
                local forOne = price / stack
                if not cheapest[key] or forOne < cheapest[key] then
                    cheapest[key] = forOne
                end
            elseif ending <= goneAt + tolerance then
                lapsed = lapsed + 1
            else
                local n = #left
                left[n + 1], left[n + 2], left[n + 3], left[n + 4], left[n + 5], left[n + 6] = key, stack, price, ending, sellerNew, item
            end
        end, oldT0)
    end

    -- Are the ends to be gone by? Where the leftovers mostly have their like in the later scan
    -- with another end, they are not (the game's time left is coarser than thought, or the clock
    -- was set): such a pair is then one listing, not one gone and one new.
    local apartCount = 0
    for at = 1, #left, 6 do
        if Unmatched(byKey[left[at]], left[at + 1], left[at + 2], left[at + 4]) then
            apartCount = apartCount + 1
        end
    end
    local timesOff = apartCount >= TIMES_OFF_MIN and apartCount > stayed

    -- Second pass: a leftover is gone, and what was seen of its going is its kind.
    local records, times, went = {}, {}, 0
    -- (gsl-demand part 3, 2026-12-07: of those that went, the ones that count as sold, GoneUtils.LikelySale: no cheaper
    -- listing of the item stayed and it was not put up anew. The comparison keeps their number, a trader's traffic.)
    local likely = 0
    local refused, said = 0, nil
    local oldPlaces = {}        -- the earlier scan's item -> its place in the one item list (the packed form)
    local windowHours = math.max(1, math.ceil((goneAt - old.at) / 3600))
    for at = 1, #left, 6 do
        local key, stack, price, ending, sellerNew = left[at], left[at + 1], left[at + 2], left[at + 3], left[at + 4]
        local list = byKey[key]
        local same, reposted = Unmatched(list, stack, price, sellerNew)
        if timesOff and same then
            list[same + 3] = -list[same + 3]
            stayed = stayed + 1
            local forOne = price / stack
            if not cheapest[key] or forOne < cheapest[key] then
                cheapest[key] = forOne
            end
        else
            went = went + 1
            local cheaperStayed = cheapest[key] ~= nil and cheapest[key] < price / stack
            local kind, leftHours = GoneUtils.Kind(cheaperStayed, reposted), math.max(0, math.floor((ending - goneAt) / 3600))
            if not cheaperStayed and not reposted then
                likely = likely + 1
            end
            if placeOf then
                local item = left[at + 5]
                local place = oldPlaces[item]
                if place == nil then
                    place = oldT0 and item or placeOf(oldItems[item] or "") or false
                    oldPlaces[item] = place
                end
                local record, why = GoneUtils.Encode(place or 0, stack, price, goneAt, kind, windowHours, leftHours)
                said = why or said
                if record then
                    records[#records + 1], times[#times + 1] = record, goneAt
                else
                    refused = refused + 1
                end
            else
                records[went] = GoneUtils.EncodeToday(key, stack, price, goneAt, kind, windowHours, leftHours)
                times[went] = goneAt
            end
        end
    end

    local new_ = 0
    for _, list in pairs(byKey) do
        for at = 4, #list, 4 do
            if list[at] > 0 then
                new_ = new_ + 1
            end
        end
    end
    local flags = (old.done and 0 or FLAG_OLD_PARTIAL) + (((old.seams or 0) + (new.seams or 0)) > 0 and FLAG_SEAM or 0) + (timesOff and FLAG_TIMES_OFF or 0)
    -- The listings the daily pass shed from the earlier scan had run out: counted as they would
    -- have been, before and ran out (ScanUtils.Shed keeps their number).
    local ended = tonumber(old.ended) or 0
    before, lapsed = before + ended, lapsed + ended
    return { records = records, times = times, at = goneAt, windowHours = windowHours, before = before, stayed = stayed, went = went, lapsed = lapsed, new = new_, flags = flags, likely = likely,
        oldPartial = not old.done, timesOff = timesOff, drift = drift, apart = apartCount, v = placeOf and 2 or nil, refused = refused, said = said }
end

---@param result table GoneUtils.Compare's, or a comparison read back
---@return string a comparison as it is kept
---EachBlock's walk with no iterator made: `each(block, keys, newest, oldest, part, number)` for every block
---of a trader's record, in EachBlock's order and with its arguments (tip, 2026-12-07). EachBlock makes a
---table and a closure a record; an item's own read walks every trader's record twice (its pace, its sold
---count), and an item's tooltip made that read for every item the Market's index does not hold: some 40 KB
---of garbage a tooltip at the owner's scale.
---@param record table|nil
---@param keyOf table|nil as EachBlock's
---@param each fun(block: string, keys: table|nil, newest: integer|nil, oldest: integer|nil, part: string, number: integer)
function GoneUtils.EachBlockDo(record, keyOf, each)
    if type(record) ~= "table" then
        return
    end
    local old = record.old
    if type(old) == "table" and type(old.blocks) == "table" then
        for k, block in ipairs(old.blocks) do
            each(block, nil, old.bn and old.bn[k], old.bo and old.bo[k], "old", k)
        end
    end
    local packed = record.v == 2
    if packed and not keyOf then
        keyOf = GoneUtils.KeyCache()
    end
    for k, block in ipairs(record.blocks) do
        each(block, packed and keyOf or nil, record.bn and record.bn[k], record.bo and record.bo[k], "own", k)
    end
end

---(gsl-demand part 3, 2026-12-07. The owner, 2026-12-07 about 03:30: "Ultimately, we want to determine which cities
---have the highest amount of traffic." A ninth number from this build on: `likely`, the goings that count as sold
---(GoneUtils.Compare), which a trader's traffic is counted from. Two to four bytes a line, 40 lines a trader at
---most. A line kept before has eight numbers and stays as it is, never rewritten ("just wouldnt want to have to
---wipe all data again."): one read back and written again is the same eight.)
function GoneUtils.ComparisonText(result)
    local text = string.format("%d,%d,%d,%d,%d,%d,%d,%d", result.at - StoreUtils.EPOCH, result.windowHours, result.before, result.stayed, result.went, result.lapsed, result.new, result.flags)
    if result.likely then
        text = text .. "," .. string.format("%d", result.likely)
    end
    return text
end

---@param text any a comparison as it is kept
---@return table|nil { at, windowHours, before, stayed, went, lapsed, new, flags, oldPartial, seam, timesOff }
function GoneUtils.ReadComparison(text)
    if type(text) ~= "string" then
        return nil
    end
    -- (A ninth number from the demand build on: the goings that count as sold. A line kept before has eight and reads as it did.)
    local at, window, before, stayed, went, lapsed, new_, flags, likely = GoneUtils.ComparisonNumbers(text)
    if not at then
        return nil
    end
    return { at = at, windowHours = window, before = before, stayed = stayed, went = went, lapsed = lapsed,
        new = new_, flags = flags, oldPartial = flags % 2 >= 1, seam = flags % 4 >= 2, timesOff = flags % 8 >= 4, likely = likely }
end

---A comparison's numbers with no table and no string made (GoneUtils.Demand reads every comparison
---kept, some 2,500 at the owner's scale, whenever the traders' figures are worked out anew).
---@param text any a comparison as it is kept
---@return integer|nil at nil where it is no comparison
---@return integer windowHours, integer before, integer stayed, integer went, integer lapsed, integer new, integer flags
---@return integer|nil likely the goings that count as sold; nil in a line kept through 0.37.2
function GoneUtils.ComparisonNumbers(text)
    if type(text) ~= "string" then
        return nil
    end
    local v1, v2, v3, v4, v5, v6, v7, v8, v9 = 0, 0, 0, 0, 0, 0, 0, 0, 0
    local field, value, digits = 1, 0, 0
    for p = 1, #text + 1 do
        local c = byte(text, p)
        if c and c >= 48 and c <= 57 then
            value, digits = value * 10 + c - 48, digits + 1
        elseif (c == nil or c == 44) and digits > 0 then
            if field == 1 then v1 = value elseif field == 2 then v2 = value elseif field == 3 then v3 = value elseif field == 4 then v4 = value
            elseif field == 5 then v5 = value elseif field == 6 then v6 = value elseif field == 7 then v7 = value elseif field == 8 then v8 = value
            elseif field == 9 then v9 = value else return nil end
            field, value, digits = field + 1, 0, 0
        else
            return nil
        end
    end
    if field < 9 then
        return nil
    end
    return v1 + StoreUtils.EPOCH, v2, v3, v4, v5, v6, v7, v8, field > 9 and v9 or nil
end

-- A comparison kept through 0.37.2 has no count of the goings that count as sold (`likely`), only of
-- all that went: its likely sales are taken as this share of them. AN ESTIMATE: of the listings gone
-- and not bought of the 19 items the owner's log explains, 131 of 199 count as sold (the goings in
-- test/fixtures/demand_log.lua, counted by a check). Those are 19 items picked because they sell, so
-- for a whole trader the share likely reads high: the design's own check (reports/demand/design.md,
-- 8.2) found 0.14 to 1.01 sales a listing gone at his guilds' traders. A figure that rests on it is
-- marked (`est`; "~" in Status), and the own-guild check's lines are what a later build corrects it
-- from. It is read only until such a line leaves the 40 kept of its trader: every new line holds
-- the count.
GoneUtils.LIKELY_OF_WENT = 2 / 3
---What the comparisons kept say of every trader (the demand design, parts 1 and 3; pure): how long
---each was watched and how much sold there. Kept by guild, never by place: traders change place
---every week.
---  x3       its watched hours of the last QueryUtils.RATE.HORIZON_H, each weighted by its age (e^(-age / TAU_H))
---  x28      its watched hours of the last FLAT_H, as they are
---  traffic  the listings that went from it and count as sold, a day: over x3 (never less than LEAST_H
---           of it), or over x28 where it was not watched in the horizon; nil with neither
---  est      the traffic rests in part on lines with no count of the likely sales (LIKELY_OF_WENT)
---The busy line is the lowest traffic of the busiest third of the traders that have one, the
---player's own guilds' among them (FinderUtils.BusyLine's rule: relative, so every player who
---rescans has busy traders). The player's own guilds' traders are read from their scans like any
---other (the owner, 2026-12-07 about 03:40: "We don't want to rely too much on the guilds that I
---happen to be a part of"); what their own sales add is QueryUtils.PaceAddSale's.
---@param records table<integer, table> the traders' gone records (their `cmp`: the comparisons)
---@param own table<integer, boolean> the player's own guilds
---@param now integer
---@return table { traders = { [guildId] = { x3, x28, traffic, est, windows, rank } }, ranked: integer[] (the guilds with a figure, the busiest first), others = { [guildId] = true } (the watched traders of other guilds), busy: number|nil, watched: integer (their number: watched in FLAT_H),
---  recent: integer (of them, those watched in the horizon), own: integer (the player's guilds), meanX28: number (the watched traders' average watched hours) }
function GoneUtils.Demand(records, own, now)
    local RATE = QueryUtils.RATE
    local TAU, HORIZON, FLAT, LEAST = RATE.TAU_H, RATE.HORIZON_H, RATE.FLAT_H, RATE.LEAST_H
    local exp = math.exp
    local traders, figures, others, ranked = {}, {}, {}, {}
    local watched, recent, sumX28 = 0, 0, 0
    for guildId, record in pairs(records) do
        local x3, hours3, sold3, x28, sold28, est, windows = 0, 0, 0, 0, 0, false, 0
        for _, text in ipairs(type(record) == "table" and type(record.cmp) == "table" and record.cmp or {}) do
            local at, window, before, stayed, went, _lapsed, new_, flags, likely = GoneUtils.ComparisonNumbers(text)
            if at and window > 0 and at <= now + HOUR then
                -- A comparison whose earlier scan stopped early saw only the listings of the pages read: its
                -- hours count at the share of the store that scan held (its listings against the store's now),
                -- so its goings are set against the watching there was (found in review, 2026-12-07: counted
                -- whole, a trader's traffic and its items' rates read low after a scan that stopped early).
                local share = 1
                if flags % 2 >= 1 and stayed + new_ > 0 then
                    share = math.min(1, before / (stayed + new_))
                end
                local from = math.max(0, (now - at) / HOUR)      -- hours ago: the window's end
                local to = from + window                         -- and its beginning
                if from < FLAT then
                    if not likely then
                        likely, est = went * GoneUtils.LIKELY_OF_WENT, true
                    end
                    windows = windows + 1
                    local inside = math.min(to, FLAT) - from
                    x28, sold28 = x28 + inside * share, sold28 + likely * inside / window
                    if from < HORIZON then
                        local upTo = math.min(to, HORIZON)
                        local weighted = TAU * (exp(-from / TAU) - exp(-upTo / TAU))
                        x3, hours3 = x3 + weighted * share, hours3 + (upTo - from) * share
                        -- (Its sales at the weight of its part of the horizon: weighted / hours is that part's mean weight.)
                        sold3 = sold3 + likely * weighted / window
                    end
                end
            end
        end
        if x28 > 0 then
            local traffic
            if x3 > 0 then
                -- (Never less than LEAST_H of watching, at the weight its watched hours have.)
                traffic = 24 * sold3 / (x3 * math.max(1, LEAST / hours3))
            else
                traffic = 24 * sold28 / math.max(x28, LEAST)
            end
            traders[guildId] = { x3 = x3, x28 = x28, traffic = traffic, est = est, windows = windows }
            figures[#figures + 1] = traffic
            ranked[#ranked + 1] = guildId
            if not own[guildId] then
                others[guildId] = true
                watched, sumX28 = watched + 1, sumX28 + x28
                if x3 > 0 then
                    recent = recent + 1
                end
            end
        end
    end
    table.sort(figures, function(a, b) return a > b end)
    local busy = figures[math.max(1, math.ceil(#figures / 3))]
    -- The traders in order, the busiest first (the same order whatever order the records came in: by guild id where two are alike).
    table.sort(ranked, function(a, b)
        if traders[a].traffic ~= traders[b].traffic then
            return traders[a].traffic > traders[b].traffic
        end
        return a < b
    end)
    for rank, guildId in ipairs(ranked) do
        traders[guildId].rank = rank
    end
    local ownCount = 0
    for _ in pairs(own) do
        ownCount = ownCount + 1
    end
    return { traders = traders, others = others, ranked = ranked, busy = busy, watched = watched, recent = recent, own = math.max(1, ownCount), meanX28 = watched > 0 and sumX28 / watched or 0 }
end

---A trader's traffic in words (gsl-demand part 3), for a scan's end and the scans' table.
---@param perDay number|nil the listings that went from it and count as sold, a day (GoneUtils.Demand's `traffic`)
---@param est boolean|nil it rests in part on lines kept before the count (LIKELY_OF_WENT)
---@param busy boolean|nil one of the busiest third (said where three or more have a figure)
---@param rank integer|nil its place among the traders with a figure, the busiest 1
---@param of integer|nil how many those are
---@return string|nil nil where there is no figure
function GoneUtils.TrafficWords(perDay, est, busy, rank, of)
    if not perDay then
        return nil
    end
    local text = perDay < 0.5 and "Under one listing sold a day here" or GSL.Fmt("About %s listing(s) sold a day here", GoneUtils.TrafficNumber(perDay))
    if rank and of then
        text = text .. GSL.Fmt(", number %d of the %d trader(s) rescanned", rank, of)
    end
    -- (Busy is said from three traders on: with one or two rescanned the busiest third is every one of them.)
    text = text .. ((busy and of and of >= 3) and " (busy)." or ".")
    if est then
        text = text .. " In part an estimate: rescans from before this version counted every listing gone."
    end
    return text
end

---@param perDay number
---@return string "1,240", "24", "3.0"
function GoneUtils.TrafficNumber(perDay)
    if perDay >= 10 then
        return QueryUtils.Number(math.floor(perDay + 0.5))
    end
    return string.format("%.1f", perDay)
end

---@param hours integer
---@return string "5 h", "3 d"
local function Span(hours)
    if hours < 48 then
        return string.format("%dh", hours)
    end
    return string.format("%dd", math.floor(hours / 24 + 0.5))
end

---A comparison in words, for the scan's end and the scans' table.
---@param comparison table GoneUtils.Compare's or ReadComparison's
---@return string "Against the scan 3 d before: 4,100 listing(s) still there, 412 gone with time left (sold or taken down), 150 run out, 510 new."
function GoneUtils.Sentence(comparison)
    local Number = QueryUtils.Number
    local text = string.format("Against the scan %s before: %s listing(s) still there, %s gone with time left (sold or taken down), %s run out", Span(comparison.windowHours),
        Number(comparison.stayed), Number(comparison.went), Number(comparison.lapsed))
    -- An earlier scan that stopped early had not read the whole store: what is new to it is not new to the store.
    if not comparison.oldPartial then
        text = text .. string.format(", %s new", Number(comparison.new))
    end
    return text .. "."
end

-- ---------------------------------------------------------------- lines

---A line in the packed form.
---@param place integer
---@param goings integer that count for pace (not bought, not put up anew)
---@param sales integer likely sales (GoneUtils.LikelySale)
---@param middle number their middle price for one, gold: kept to the hundredth
---@param busy integer|nil of the likely sales, those at busy traders (nil: 0); never more than the sales
---@return string|nil line 15 bytes; nil where the place is past the limit (refused)
---@return string|nil said "place" (refused), "goings", "sales", "middle" (kept at the limit)
function GoneUtils.EncodeLine(place, goings, sales, middle, busy)
    local L, said, why = GoneUtils.LIMITS, nil, nil
    place = floor(tonumber(place) or 0)
    if place < 1 or place > L.place then
        return nil, "place"
    end
    goings, why = Clamp(goings, L.goings, "goings")
    said = why or said
    sales, why = Clamp(sales, L.sales, "sales")
    said = why or said
    local hundredths
    hundredths, why = Clamp((tonumber(middle) or 0) * 100 + 0.5, L.middle, "middle")
    said = why or said
    busy = math.min(sales, math.max(0, floor(tonumber(busy) or 0)))
    local E = StoreUtils.ENCODE
    return char(E[floor(place / B2)], E[floor(place / B1) % B1], E[place % B1], E[floor(goings / B1)], E[goings % B1], E[floor(sales / B1)], E[sales % B1],
        E[floor(hundredths / (B3 * B2)) % B1], E[floor(hundredths / B4) % B1], E[floor(hundredths / B3) % B1], E[floor(hundredths / B2) % B1], E[floor(hundredths / B1) % B1], E[hundredths % B1],
        E[floor(busy / B1)], E[busy % B1]), said
end

---Call `each(place, goings, sales, middle, busy)` for every line of a block (the middle in gold, to the hundredth; busy: of the sales, those at busy traders).
---@param block string
---@param each function
function GoneUtils.EachLine(block, each)
    local D = StoreUtils.DECODE
    for p = 1, #block - 14, 15 do
        local a, b, c, d, e, f, g, h, i, j, k, l, m, n, o = byte(block, p, p + 14)
        each(D[a] * B2 + D[b] * B1 + D[c], D[d] * B1 + D[e], D[f] * B1 + D[g], (((((D[h] * B1 + D[i]) * B1 + D[j]) * B1 + D[k]) * B1 + D[l]) * B1 + D[m]) / 100, D[n] * B1 + D[o])
    end
end

---@param time integer seconds since 1970
---@return integer the day it lies in, days since StoreUtils.EPOCH
function GoneUtils.Day(time)
    return floor((time - StoreUtils.EPOCH) / GoneUtils.DAY)
end

---@param time integer
---@return integer the week it lies in, weeks since StoreUtils.EPOCH
function GoneUtils.Week(time)
    return floor((time - StoreUtils.EPOCH) / GoneUtils.WEEK)
end

---@param span string "days" or "weeks"
---@param number integer
---@return integer from
---@return integer to the span is [from, to)
function GoneUtils.SpanOf(span, number)
    local length = span == "days" and GoneUtils.DAY or GoneUtils.WEEK
    return StoreUtils.EPOCH + number * length, StoreUtils.EPOCH + (number + 1) * length
end

---The time a line's goings are read at: the middle of its span (of what of it has passed). A
---window holds the line whole where half its span or more lies inside it (the study's
---P.WeekShare for pace and the sold figure), which is where this time does.
---@param from integer
---@param to integer
---@param now integer
---@return number
function GoneUtils.LineTime(from, to, now)
    return (from + math.max(from, math.min(to, now))) / 2
end

---Every span of lines: `each(span, number, blocks, from, to)`, the days first, each in order.
---@param lines table Store.Gone(): { days = { [day] = blocks }, weeks = { [week] = blocks } }
---@param each function
function GoneUtils.EachSpan(lines, each)
    for _, span in ipairs({ "days", "weeks" }) do
        local set, numbers = lines[span], {}
        if type(set) == "table" then
            for number in pairs(set) do
                numbers[#numbers + 1] = number
            end
            table.sort(numbers)
            for _, number in ipairs(numbers) do
                local from, to = GoneUtils.SpanOf(span, number)
                each(span, number, set[number], from, to)
            end
        end
    end
end

---What the lines take by the add-on's own count (Lua 5.1's sizes): their blocks and a table a span.
---@param lines table
---@return integer bytes
---@return integer lines
function GoneUtils.LinesBytes(lines)
    local bytes, count, strings = 2 * 64, 0, 0
    GoneUtils.EachSpan(lines, function(_span, _number, blocks)
        bytes = bytes + StoreUtils.BytesOf(blocks) + 64 + 16
        strings = strings + #blocks
        for _, block in ipairs(blocks) do
            count = count + floor(#block / GoneUtils.LINE_SIZE)
        end
    end)
    return bytes, count, strings
end

---The middle of prices each held so many times (a line's middle as often as it had likely sales):
---the same as GoneUtils.Middle of them written out, with no list made; fewer than MIN_SALES in
---all, their mean.
---@param values number[] put in order here, with their weights
---@param weights integer[]
---@return number|nil nil where the weights add up to nothing
function GoneUtils.MiddleOf(values, weights)
    local count, order = 0, {}
    for index = 1, #values do
        count = count + weights[index]
        order[index] = index
    end
    if count <= 0 then
        return nil
    end
    table.sort(order, function(a, b)
        if values[a] ~= values[b] then
            return values[a] < values[b]
        end
        return a < b
    end)
    local cut = 0
    if count >= GoneUtils.MIN_SALES then
        cut = math.min(floor(count * GoneUtils.TRIM + 0.5), floor((count - 1) / 2))
    end
    local skip, take, sum, taken = cut, count - 2 * cut, 0, 0
    for _, index in ipairs(order) do
        local weight = weights[index]
        local skipped = math.min(skip, weight)
        skip, weight = skip - skipped, weight - skipped
        local used = math.min(take - taken, weight)
        sum, taken = sum + used * values[index], taken + used
    end
    return sum / taken
end

---MiddleOf of two prices with their weights, with no list made (two lines of one item merged).
---@return number
function GoneUtils.Middle2(v1, w1, v2, w2)
    if w1 <= 0 then
        return w2 > 0 and v2 or 0
    elseif w2 <= 0 then
        return v1
    end
    local lo, wl, hi, wh = v1, w1, v2, w2
    if v2 < v1 then
        lo, wl, hi, wh = v2, w2, v1, w1
    end
    local count = w1 + w2
    local cut = 0
    if count >= GoneUtils.MIN_SALES then
        cut = math.min(floor(count * GoneUtils.TRIM + 0.5), floor((count - 1) / 2))
    end
    -- cut off the low end, then off the high end (what is left is count - 2 cut)
    local off = math.min(cut, wl)
    wl, wh = wl - off, wh - (cut - off)
    off = math.min(cut, wh)
    wh, wl = wh - off, wl - (cut - off)
    return (lo * wl + hi * wh) / (wl + wh)
end

local LINE_BLOCK_BYTES = GoneUtils.LINE_SIZE * GoneUtils.LINES_PER_BLOCK

---Two runs of lines, each in the order of its places, as one (an item's two lines made one:
---goings and likely sales added, their middles taken together, GoneUtils.Middle2). Read by
---position and copied a run of lines at a time: no table and no string a line.
---@param a string[] blocks
---@param b string[] blocks
---@return string[] blocks of LINES_PER_BLOCK lines
---@return string|nil said a field past its limit in a line made one (kept at the limit)
function GoneUtils.MergeLines(a, b)
    local R, D, SIZE = StoreUtils.ReadDigits, nil, GoneUtils.LINE_SIZE
    -- Runs of lines are copied into the blocks as they are written (StoreUtils.NewBlockWriter), a
    -- block joined from its own runs: through coder-gone a span's runs were joined whole and cut
    -- again, one copy more of the span (1.5 MB a slice at a full gone store: coder-daily).
    local writer, said = StoreUtils.NewBlockWriter(LINE_BLOCK_BYTES), nil
    local runBlock, runFrom, runTo = nil, 0, 0
    local function Flush()
        if runBlock then
            writer.Put(runBlock, runFrom, runTo)
            runBlock = nil
        end
    end
    local ai, ap, bi, bp = 1, 1, 1, 1
    while true do
        while a[ai] and ap > #a[ai] - (SIZE - 1) do
            ai, ap = ai + 1, 1
        end
        while b[bi] and bp > #b[bi] - (SIZE - 1) do
            bi, bp = bi + 1, 1
        end
        local blockA, blockB = a[ai], b[bi]
        local pa = blockA and R(blockA, ap, 3)
        local pb = blockB and R(blockB, bp, 3)
        if not pa and not pb then
            break
        end
        if pa and (not pb or pa < pb) or pb and (not pa or pb < pa) then
            local block, at = blockA, ap
            if not pa or (pb and pb < pa) then
                block, at = blockB, bp
                bp = bp + SIZE
            else
                ap = ap + SIZE
            end
            if runBlock == block and runTo == at - 1 then
                runTo = at + SIZE - 1
            else
                Flush()
                runBlock, runFrom, runTo = block, at, at + SIZE - 1
            end
        else
            Flush()
            local g1, s1, m1 = R(blockA, ap + 3, 2), R(blockA, ap + 5, 2), R(blockA, ap + 7, 6) / 100
            local g2, s2, m2 = R(blockB, bp + 3, 2), R(blockB, bp + 5, 2), R(blockB, bp + 7, 6) / 100
            local line, why = GoneUtils.EncodeLine(pa, g1 + g2, s1 + s2, GoneUtils.Middle2(m1, s1, m2, s2), R(blockA, ap + 13, 2) + R(blockB, bp + 13, 2))
            said = why or said
            writer.Put(line)
            ap, bp = ap + SIZE, bp + SIZE
        end
    end
    Flush()
    return writer.Blocks(), said
end

---Packed records (a run of them, one string) into blocks of PER_BLOCK, each with its newest and
---oldest going read off its records (StoreUtils.Pack's for a run: no string a record).
---@param blocks string[]
---@param bn integer[]
---@param bo integer[]
---@param all string records one after another
function GoneUtils.PackRun(blocks, bn, bo, all)
    local R, EPOCH, size = StoreUtils.ReadDigits, StoreUtils.EPOCH, GoneUtils.SIZE * GoneUtils.PER_BLOCK
    for p = 1, #all, size do
        local block = string.sub(all, p, p + size - 1)
        local newest, oldest = nil, nil
        for q = 11, #block, GoneUtils.SIZE do
            local at = EPOCH + R(block, q, 3) * HOUR
            newest, oldest = math.max(newest or at, at), math.min(oldest or at, at)
        end
        blocks[#blocks + 1], bn[#bn + 1], bo[#bo + 1] = block, newest, oldest
    end
end

---A line taken into the sold figure: its middle as often as it had likely sales, where its time
---(GoneUtils.LineTime) lies inside the figure's days.
---@param gathering table GoneUtils.NewFigures'
---@param key string
---@param sales integer
---@param middle number
---@param at number GoneUtils.LineTime's
---@return integer|nil counted how many sales the figure took of it (GoneUtils.LineCountsAsSales): the known sales' count adds them
function GoneUtils.AddLineFigure(gathering, key, sales, middle, at)
    if GoneUtils.LineCountsAsSales(gathering.since, sales, middle, at) == 0 then
        return
    end
    local prices = gathering.prices[key]
    if not prices then
        prices = {}
        gathering.prices[key] = prices
    end
    for _ = 1, sales do
        prices[#prices + 1] = middle
    end
    return sales
end

---How many sales a folded line counts as (the storage rework's word for GoneUtils.CountsAsSale, 0.33.7:
---one test for the gone figure and for the count of known sales, FinderUtils.SoldOf): the likely sales
---it holds, every one, where its time (GoneUtils.LineTime) lies in the stretch the gone figure counts
---and it has a middle price; else none. A line is of other guilds' stores only.
---@param since integer
---@param sales integer the line's likely sales
---@param middle number their middle price for one
---@param at number GoneUtils.LineTime's
---@return integer
function GoneUtils.LineCountsAsSales(since, sales, middle, at)
    if at < since or sales < 1 or middle <= 0 then
        return 0
    end
    return sales
end

---Goings taken into an item's newest and second-newest (how fast it sells: DealsUtils.Second).
---@param newest table<any, number>
---@param second table<any, number>
---@param key any
---@param at number
---@param count integer goings at that time
function GoneUtils.TakeGoings(newest, second, key, at, count)
    local first = newest[key] or 0
    if at > first then
        newest[key], second[key] = at, count >= 2 and at or (first > 0 and first or second[key])
    elseif at > (second[key] or 0) then
        second[key] = at
    end
end

---What a trader's record takes by the add-on's own count, Lua 5.1's sizes (StoreUtils.BytesOf: a
---string 25 bytes and its length, its slot 16): its blocks in both forms with their two times
---each, its comparisons, and its tables at 64 bytes each. (Through 0.32.0 a block was counted at
---its length and 32.)
---@param record table
---@return integer bytes
function GoneUtils.RecordBytes(record)
    local bytes = StoreUtils.BytesOf(record.blocks) + 32 * #record.blocks + StoreUtils.BytesOf(record.cmp or {}) + 5 * 64
    return bytes + GoneUtils.OldBytes(record)
end

---@param record table
---@return integer bytes of the earlier ones it carries beside it (`old`, an older form); 0 where none
function GoneUtils.OldBytes(record)
    local old = record.old
    if type(old) == "table" and type(old.blocks) == "table" then
        return StoreUtils.BytesOf(old.blocks) + 32 * #old.blocks + 4 * 64
    end
    return 0
end

local NO_KEYS = {}      -- Overflow reads no record: the key lookup is not made

---The blocks to drop so that what is kept fits: the oldest first, whichever trader's, of the packed form alone.
---@param records table<integer, table> the traders' records
---@param maxBytes integer
---@param lines table|nil the lines of the gone listings folded (Store.Gone(): days, weeks), counted and dropped as blocks too
---@return table[] { guildId, part ("old", "own"), block: integer } or { span ("days", "weeks"), number, block } in the order to drop them; a block's number is its place before any is dropped
function GoneUtils.Overflow(records, maxBytes, lines)
    local bytes, blocks = 0, {}
    for guildId, record in pairs(records) do
        -- (An unmarked record, and the earlier ones a marked record carries beside it as `old`, are passed over: neither
        -- counted for room nor dropped for it. StoreUtils, "older forms".)
        if not StoreUtils.OlderGone(record) then
            bytes = bytes + GoneUtils.RecordBytes(record) - GoneUtils.OldBytes(record)
            for block, _keys, newest, _oldest, part, number in GoneUtils.EachBlock(record, NO_KEYS) do
                if part ~= "old" then
                    blocks[#blocks + 1] = { guildId = guildId, part = part, block = number, newest = newest or 0, bytes = #block + 25 + 16 + 32 }
                end
            end
        end
    end
    if lines and GoneUtils.EachSpan then
        bytes = bytes + GoneUtils.LinesBytes(lines)
        GoneUtils.EachSpan(lines, function(span, number, list, _from, to)
            for index, block in ipairs(list) do
                blocks[#blocks + 1] = { span = span, number = number, block = index, newest = to, bytes = #block + 25 + 16 }
            end
        end)
    end
    if bytes <= maxBytes then
        return {}
    end
    table.sort(blocks, function(a, b)
        if a.newest ~= b.newest then
            return a.newest < b.newest
        end
        if (a.guildId or 0) ~= (b.guildId or 0) then
            return (a.guildId or 0) < (b.guildId or 0)
        end
        if (a.part or a.span) ~= (b.part or b.span) then
            return (a.part or a.span) < (b.part or b.span)
        end
        if (a.number or 0) ~= (b.number or 0) then
            return (a.number or 0) < (b.number or 0)
        end
        return a.block < b.block
    end)
    local drop = {}
    for _, entry in ipairs(blocks) do
        if bytes <= maxBytes then
            break
        end
        bytes = bytes - entry.bytes
        drop[#drop + 1] = entry
    end
    return drop
end

-- ---------------------------------------------------------------- the scan under way, page by page (provisional)
-- (gsl-livescan, 2026-12-07.) James, 2026-12-07: "while a scan is completing and we're literally just filtering and
-- inferring sales from a trader, the scans tab could potentially show the one we're scanning at the top? By clicking on
-- it, we might be able to see the inferred sales as they come in", and "It would be cool to see sales within the
-- guild, like inferred sales or cancellations or whatever."
-- A scan reads the store newest first: the most time left first, so the ends of the listings read fall page by page.
-- A listing of the scan before whose end lies TOLERANCE_S or more past the point the scan has read would have been
-- met by now if it still stood (two readings of one end agree to within TOLERANCE_S, as Compare matches them); not
-- met, it went. So the comparison runs as the pages come (RunPage), on the same rule as Compare's: the same item,
-- stack, price and seller, the closest end within TOLERANCE_S. What it finds is provisional: what was seen of a
-- going (a cheaper like that stayed, its seller's listing put up anew) is of the pages read so far, the ends are
-- always gone by (Compare drops them where most do not agree), and it is let go when the scan ends: Gone.Compare,
-- over the whole store, is the word of record.
-- Held while the scan runs, never saved: the scan before's listings as one number each, in the order of their ends
-- (`order`: the end's minutes, its block and its place there); the listings read whose end lies within two
-- TOLERANCE_S of the point read (`win`, by item key: stack, price, seller, end, four a listing, the end negative once
-- matched); by item key the lowest price for one that stayed (`cheapest`); the item and seller of the listings read
-- that nothing matched (`unmatched`, RUN_UNMATCHED at most); and the goings, RUN_KEPT at most, the rest counted.
GoneUtils.RUN_KEPT = 300            -- goings named; the rest are counted (`more`)
GoneUtils.RUN_MOST = 30000          -- a scan before of more listings is compared at the end alone
local RUN_UNMATCHED = 2000          -- listings read that nothing matched, kept to tell a listing put up anew
local RUN_SLOT = 128                -- a block holds 120 listings at most (1,800 bytes of 15): its place in `order`
local RUN_BLOCK = RUN_SLOT * 131072 -- the block's number under that (2^17 blocks), the end's minutes over it
local LISTING_SIZE = 15

-- Why a scan under way has no provisional list: the words for it.
GoneUtils.RUN_WHY = {
    first = "This is the first scan of this store: nothing to compare with yet. The next scan says what went from it.",
    resumed = "Taken up again mid-store: what went is worked out when the scan ends.",
    form = "The scan before is in an older form: what went is worked out when this scan ends.",
    large = "The scan before is too large to compare page by page: what went is worked out when this scan ends.",
    broken = "A listing left the scan before while this one ran: what went is worked out when this scan ends.",
    order = "This scan does not read the store newest first: what went is worked out when it ends.",
}

---A comparison to run page by page against the scan before, as a scan reads its pages newest first.
---@param old GuildSalesLedgerTrader the scan before: the one Gone.Compare compares with at the end (packed)
---@return table|nil running nil where none can run
---@return string|nil why RUN_WHY's key where none can run
function GoneUtils.Running(old)
    if type(old) ~= "table" or old.v ~= 2 or type(old.t0) ~= "number" or type(old.blocks) ~= "table" then
        return nil, "form"
    end
    if (old.n or 0) > GoneUtils.RUN_MOST then
        return nil, "large"
    end
    local t0, order, lens = old.t0, {}, {}
    for k, block in ipairs(old.blocks) do
        lens[k] = #block
        local p = 0
        StoreUtils.EachSale(block, function(_item, _stack, _price, ending)
            order[#order + 1] = math.max(0, floor((ending - t0) / 60 + 0.5)) * RUN_BLOCK + k * RUN_SLOT + p
            p = p + 1
        end, t0)
    end
    table.sort(order)       -- the latest end last: walked from there
    local names = {}
    GSL.ScanUtils.EachSeller(old, function(place, name)
        names[place] = GSL.ScanUtils.PackName(name)
    end)
    return { old = old, order = order, next = #order, lens = lens, names = names, sellers = {}, win = {}, cheapest = {}, unmatched = {}, unmatchedN = 0,
        list = {}, more = 0, went = 0, stayed = 0, pages = 0, readTo = nil, keyOf = GoneUtils.KeyCache() }
end

---A listing read that nothing matched, by its item and seller: what tells a listing of the scan before put up anew.
local function Unmatch(running, key, seller)
    if seller > 0 and running.unmatchedN < RUN_UNMATCHED then
        local id = key .. "|" .. seller
        if not running.unmatched[id] then
            running.unmatched[id] = true
            running.unmatchedN = running.unmatchedN + 1
        end
    end
end

---A page of the scan under way read: its listings join those read, and the listings of the scan before whose end
---now lies past the point read are matched, or are gone.
---@param running table GoneUtils.Running's
---@param listings string[] the page's listings as the scan keeps them (the packed form, 15 bytes each)
---@param t0 integer the scan under way's t0
---@param placeOf fun(name: string): integer|nil the scan under way's place of a seller's name (nil: not met yet)
function GoneUtils.RunPage(running, listings, t0, placeOf)
    if running.broken then
        return
    end
    local keyOf, win, low = running.keyOf, running.win, running.readTo
    local function take(item, stack, price, ending, seller)
        local key = keyOf[item]
        if key then
            local list = win[key]
            if not list then
                list = {}
                win[key] = list
            end
            local n = #list
            list[n + 1], list[n + 2], list[n + 3], list[n + 4] = stack, price, seller, ending
        end
        if not low or ending < low then
            low = ending
        end
    end
    for _, listing in ipairs(listings) do
        StoreUtils.EachSale(listing, take, t0)
    end
    running.pages = running.pages + 1
    if not low then
        return
    end
    running.readTo = low
    local tolerance = GoneUtils.TOLERANCE_S
    local old, order, names, sellers, cheapest = running.old, running.order, running.names, running.sellers, running.cheapest
    local oldT0 = old.t0
    local function judge(item, stack, price, ending, seller)
        local key = keyOf[item]
        if not key or stack < 1 then
            return
        end
        local sellerNew = 0
        if seller > 0 then
            sellerNew = sellers[seller]
            if not sellerNew then
                sellerNew = placeOf(names[seller] or "") or -1
                if sellerNew > 0 then
                    sellers[seller] = sellerNew     -- (one not met yet may be met on a later page: asked again)
                end
            end
        end
        local list = win[key]
        local best, bestApart = nil, nil
        if list and sellerNew >= 0 then
            for at = 1, #list, 4 do
                local other = list[at + 3]
                if other > 0 and list[at] == stack and list[at + 1] == price and list[at + 2] == sellerNew then
                    local apart = math.abs(other - ending)
                    if apart <= tolerance and (not bestApart or apart < bestApart) then
                        best, bestApart = at, apart
                    end
                end
            end
        end
        if best then
            list[best + 3] = -list[best + 3]
            running.stayed = running.stayed + 1
            local forOne = price / stack
            if not cheapest[key] or forOne < cheapest[key] then
                cheapest[key] = forOne
            end
            return
        end
        running.went = running.went + 1
        local gone = running.list
        if #gone < GoneUtils.RUN_KEPT then
            gone[#gone + 1] = { item = item, key = key, stack = stack, price = price, ending = ending, seller = sellerNew, page = running.pages }
        else
            running.more = running.more + 1
        end
    end
    -- The scan before's listings whose end now lies past the point read, the latest first.
    local due, at = low + tolerance, running.next
    while at >= 1 do
        local code = order[at]
        if oldT0 + floor(code / RUN_BLOCK) * 60 <= due then
            break
        end
        at = at - 1
        local slot = code % RUN_BLOCK
        local k, p = floor(slot / RUN_SLOT), slot % RUN_SLOT
        local block = old.blocks[k]
        if not block or #block ~= running.lens[k] then
            -- (A listing left the scan before meanwhile, bought or found gone by a search: its places moved.)
            running.broken = true
            break
        end
        StoreUtils.EachSale(string.sub(block, p * LISTING_SIZE + 1, (p + 1) * LISTING_SIZE), judge, oldT0)
    end
    running.next = at
    -- The listings read that no listing of the scan before can match any more: let go, those matched by none noted.
    local keep = low + 2 * tolerance
    for key, list in pairs(win) do
        local kept = 0
        for i = 1, #list, 4 do
            local ending = list[i + 3]
            if math.abs(ending) > keep then
                if ending > 0 then
                    Unmatch(running, key, list[i + 2])
                end
            else
                list[kept + 1], list[kept + 2], list[kept + 3], list[kept + 4] = list[i], list[i + 1], list[i + 2], ending
                kept = kept + 4
            end
        end
        for i = #list, kept + 1, -1 do
            list[i] = nil
        end
        if kept == 0 then
            win[key] = nil
        end
    end
end

---@return boolean the seller has a listing of the item among those read that nothing matched
local function RunReposted(running, key, seller)
    if seller <= 0 then
        return false
    end
    if running.unmatched[key .. "|" .. seller] then
        return true
    end
    local list = running.win[key]
    for at = 1, list and #list or 0, 4 do
        if list[at + 3] > 0 and list[at + 2] == seller then
            return true
        end
    end
    return false
end

---The goings found so far, each with what is seen of it as far as the scan has read (KIND).
---@param running table|nil
---@return table[] { item (its place in the one item list), key, name, stack, price, ending, kind }, in the order found
function GoneUtils.RunningList(running)
    local out = {}
    if not running then
        return out
    end
    local items = GSL.ScanUtils.ItemsOf(running.old)
    for index, one in ipairs(running.list) do
        local cheaper = running.cheapest[one.key]
        local kind = GoneUtils.Kind(cheaper ~= nil and cheaper < one.price / one.stack, RunReposted(running, one.key, one.seller))
        local _key, _quality, name = StoreUtils.ReadItem(items[one.item] or "")
        out[index] = { item = one.item, key = one.key, name = name ~= "" and name or one.key, stack = one.stack, price = one.price, ending = one.ending, kind = kind, page = one.page }
    end
    return out
end

-- The goings named in the words at most, the latest found first.
GoneUtils.RUN_LINES = 12

---What the scan under way has found gone so far, in words, for its row on the Scans.
---@param running table|nil
---@param why string|nil RUN_WHY's key where no comparison runs
---@param list table[]|nil RunningList's, where in hand
---@return string
function GoneUtils.RunningWords(running, why, list)
    if not running then
        return GoneUtils.RUN_WHY[why or "first"] or GoneUtils.RUN_WHY.first
    end
    if running.broken then
        return GoneUtils.RUN_WHY.broken
    end
    list = list or GoneUtils.RunningList(running)
    local Number = QueryUtils.Number
    local likely = 0
    for _, one in ipairs(list) do
        if GoneUtils.LikelySale(one.kind) then
            likely = likely + 1
        end
    end
    local lines = {}
    if running.went == 0 then
        lines[1] = "Nothing of the scan before has gone so far (provisional: the scan's end compares the whole store and has the last word)."
        return lines[1]
    end
    lines[1] = string.format("%s listing(s) gone with time left so far, %s%d likely sold (provisional: the scan's end compares the whole store and has the last word).",
        Number(running.went), running.more > 0 and string.format("of the %d named ", #list) or "", likely)
    for index = #list, math.max(1, #list - GoneUtils.RUN_LINES + 1), -1 do
        local one = list[index]
        local _bought, cheaperStayed, reposted = GoneUtils.ReadKind(one.kind)
        lines[#lines + 1] = string.format("%s%s, %s: %s", one.name, one.stack > 1 and (" x" .. one.stack) or "", QueryUtils.Gold(one.price),
            reposted and "relisted (likely taken down)" or cheaperStayed and "a cheaper one stayed (maybe taken down)" or "likely sold")
    end
    local unnamed = running.went - math.min(#list, GoneUtils.RUN_LINES)
    if unnamed > 0 then
        lines[#lines + 1] = string.format("and %s more.", Number(unnamed))
    end
    return table.concat(lines, "\n")
end

GSL.GoneUtils = GoneUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("GoneUtils")
end
