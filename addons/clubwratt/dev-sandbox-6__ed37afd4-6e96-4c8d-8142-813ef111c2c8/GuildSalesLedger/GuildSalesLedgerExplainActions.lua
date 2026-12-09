-- GuildSalesLedgerExplainActions.lua: an item's account in the log (gsl-explain, part B, 2026-12-06).
--
-- Once each time the player opens one item's Listings view or Sales view in the table (from any
-- view, Trades too, or View Listings at a trader), that item's figures go to the log as a block of `explain`
-- lines (ExplainUtils): what its Fair Price, confidence, pace and deal verdicts were made of, and his
-- own trades of it (Explain.TradeLines, gsl-tradesdbg: his journal of it and its Trades rows), so a
-- fault the owner reports can be replayed off his exported log (test/replay_explain.lua). Read
-- through the add-on's own readers: the Market's row of it (Finder.ItemRow), its price as every
-- surface takes it (Finder.ItemPrice), one item's read of the scans with the rule's steps
-- (Finder.ReadItem's `steps`), the guilds' sales (Query.Sales), and the trader's results' judging
-- (Deals.JudgeListing, Deals.JudgePage): the account cannot disagree with the rule.
--
-- Written in slices on the add-on's queue (ExplainUtils.PER_STEP lines a frame), never on a
-- tooltip, a scan or by itself. The same item opened again with the same figures (the index's
-- moment, the guilds' revision and the scans' stamp) writes one line saying so. Nothing is held
-- after a block is written but the last item's key and stamp; with the log off, or no item's
-- view opened, it costs nothing. Sellers are not named; traders by their guild ids, as the log's
-- other lines have them.

local GSL = GuildSalesLedger
local ExplainUtils = GSL.ExplainUtils
local Num, Fixed, Bit, Line, Pairs, Packed = ExplainUtils.Num, ExplainUtils.Fixed, ExplainUtils.Bit, ExplainUtils.Line, ExplainUtils.Pairs, ExplainUtils.Packed

local Explain = {}

local lastKey, lastStamp = nil, nil     -- the item last explained and its stamp: "unchanged" the next time
local lastTrades = nil                  -- and the journal's stamp then (Trades.Stamp): a trade kept since writes it anew
local lastListed = nil                  -- and his listings of it then (ListedOf): one put up or gone since writes it anew

---What the item's figures rest on: the index's moment, the guilds' totals' revision, the scans kept.
---@return string
local function StampOf()
    local held = GSL.Finder.Readable()      -- (release (b): the store's view: its clock is its last whole pass)
    local scans, sum = 0, 0
    for _, traderId in ipairs(GSL.Finder.TraderIds()) do
        local record = GSL.Scan.Record(traderId)
        scans = scans + 1
        -- (Added modulo 2^31, so the sum stays a 32-bit whole number: the game's string.format writes
        -- `%d` as one, and the plain sum of 60-odd scans' times, about 1.1e11, came out as -2147483648
        -- in all 71 stamps of the owner's log, so no rescan changed the stamp and no account was
        -- written after one (gsl-pricebits, 2026-12-07; ARCHITECTURE.md, "An item's account in the log").)
        sum = (sum + (record and (record.at or 0) + (record.n or 0) or 0)) % 2147483648
    end
    return string.format("%s.%s.%d.%d", held and not held.updating and tostring(held.at) or "none", tostring(GSL.Query.Revision()), scans, sum)
end

---His listings of the item as they stand (each guild's rows of its key, as kept): a listing put up, sold or taken down
---changes it, so the account's O, M and X lines are written anew (the tradesdbg review's N1: "unchanged" went by the
---index's stamp and the journal's, which a change to his listings moves neither).
---@param key string
---@return string
local function ListedOf(key)
    local ListedUtils, parts = GSL.ListedUtils, {}
    for guildId, record in pairs(GSL.Store.Listed().guilds or {}) do
        if ListedUtils.Valid(record) then
            for _, row in ipairs(record.rows) do
                if ListedUtils.ReadRow(row) == key then
                    parts[#parts + 1] = tostring(guildId) .. ":" .. row
                end
            end
        end
    end
    table.sort(parts)
    return table.concat(parts, "|")
end

---The listings of the item that went between scans, at the traders of other guilds than the
---player's, in the stretch the gone figure counts (GoneUtils.SALE_DAYS), newest first.
---@param key string
---@param now integer
---@return table[] { each, stack, goneAt, trader, kind, windowHours, leftHours, kept, likely } the single records
---@return integer foldedGoings what of it went in that stretch that is kept in folded lines only (no single record: a count, not records)
---@return integer foldedSales the likely sales among them
---@return string[] lineItems each such line as it is kept: "goings,likelySales,middlePrice,fromHoursAgo,toHoursAgo,d|w"
local function GoneOf(key, now)
    local Gone, GoneUtils = GSL.Gone, GSL.GoneUtils
    local out = {}
    if not Gone then
        return out, 0, 0, {}
    end
    local own, kept = Gone.OwnGuilds(), {}
    for _, traderId in ipairs(GSL.Finder.TraderIds()) do
        kept[traderId] = true
    end
    local keys = { [key] = true }
    local since = now - GoneUtils.SALE_DAYS * 86400
    -- (The storage rework: a trader's records are read in whichever form they are kept, GoneUtils.EachBlock;
    -- a packed block names an item by its place in the one item list, so it is searched for the key's places.)
    local keyOf, places = GoneUtils.KeysOnly(), {}     -- (the item's own places alone: no key is made for another's)
    local itemId = GSL.StoreUtils.ItemNumbers(key)
    for _, place in ipairs(itemId and GSL.Store.PlacesOfKey(key, itemId) or {}) do
        places[#places + 1] = GoneUtils.PlaceDigits(place)
        keyOf[place] = key
    end
    -- (`was`: the counts 0.37.2 read its pace from, kept one version beside the rate (the `rate` line's `was=`): each
    -- going at a trader whose scan is kept, not bought nor put up anew, from its window's start, GoneUtils.PaceTime.
    -- The goings at the player's own guilds' traders, which those counts took too, are not read here.)
    local was = nil
    for _, traderId in ipairs(Gone.GuildIds()) do
        local record = not own[traderId] and Gone.Record(traderId) or nil
        for block, blockKeys in GoneUtils.EachBlock(record, keyOf) do
            if GoneUtils.Holds(block, keys, blockKeys and places or nil) then
                GoneUtils.Each(block, function(each, stack, price, goneAt, kind, windowHours, leftHours)
                    if each == key and goneAt >= since and stack > 0 then
                        out[#out + 1] = { price / stack, stack, goneAt, traderId, kind, windowHours, leftHours, kept[traderId] == true, GoneUtils.LikelySale(kind) }
                    end
                    local paceTime = each == key and kept[traderId] and GoneUtils.PaceTime(kind, goneAt, windowHours) or nil
                    if paceTime then
                        was = GSL.QueryUtils.CountAddSale(was, paceTime, now)
                    end
                end, blockKeys)
            end
        end
    end
    table.sort(out, function(a, b) return a[3] > b[3] end)
    -- What went longer ago than single records are kept (3 days, an item's newest 100) is in a line a
    -- day or a week, of every trader together: its counts are said, no record is made up for it.
    local foldedGoings, foldedSales, lineItems = 0, 0, {}
    Gone.EachLine(function(lineKey, goings, sales, middle, from, to, span)
        if lineKey == key and goings > 0 then
            was = GSL.QueryUtils.CountAddLine(was, goings, from, to, now)
        end
        if lineKey == key and to > since then
            foldedGoings, foldedSales = foldedGoings + goings, foldedSales + sales
            -- (The line as it is kept, for the list `H`: what the replay puts back, since no record is left of it.)
            lineItems[#lineItems + 1] = table.concat({ Num(goings), Num(sales), Num(middle), ExplainUtils.HoursAgo(from, now), ExplainUtils.HoursAgo(to, now), span == "weeks" and "w" or "d" }, ",")
        end
    end, keyOf)
    return out, foldedGoings, foldedSales, lineItems, was
end

---A verdict line of one listing: the Market's index's and the trader's results' judging.
---@return string
local function VerdictLine(key, of, listing, row, itemLink, name, quality, now)
    local DealsUtils = GSL.DealsUtils
    local rule = GSL.Deals.Rule()
    local each, stack, trader = listing[1], listing[2] or 1, listing[3]
    local price = math.floor(each * stack + 0.5)
    local pairs_ = { { "of", of }, { "each", Num(each) }, { "stack", Num(stack) }, { "trader", Num(trader) } }
    -- The Market's index: its row says what the listing leaves and whether it is the deal.
    if row then
        local margin, deal
        if of == "rep" then
            margin = row.profit
        else
            margin = row.est and DealsUtils.Margin(price, stack, row.est, DealsUtils.DEFAULT_KEEP_SHARE) or nil
        end
        deal = row.deal ~= nil and row.deal.trader == trader and row.deal.stack == stack and row.deal.price == price
        local floor = DealsUtils.Floor(row.sales, rule)
        pairs_[#pairs_ + 1] = { "market", deal and "deal" or "no" }
        pairs_[#pairs_ + 1] = { "profit", Num(margin) }
        pairs_[#pairs_ + 1] = { "pct", Num(margin and DealsUtils.Return(margin, price) or nil) }
        pairs_[#pairs_ + 1] = { "fail", ExplainUtils.MarketFail(deal, margin, floor, row.madeBy, row.why) }
    else
        pairs_[#pairs_ + 1] = { "market", "noIndex" }
    end
    -- The trader's results: their own judging of the same listing (never a copy of it).
    local itemData = { itemLink = itemLink, purchasePrice = price, stackCount = stack, sellerName = "@explain", name = name, displayQuality = quality }
    local margin, _marginTsc, _marginGuild, guildSales, tier, _listed, whose = GSL.Deals.JudgeListing(itemData)
    local found = GSL.Deals.JudgePage({ itemData })
    local deal = #found > 0
    local floor = DealsUtils.Floor(guildSales, rule)
    pairs_[#pairs_ + 1] = { "trader", deal and "deal" or "no" }
    pairs_[#pairs_ + 1] = { "margin", Num(margin) }
    pairs_[#pairs_ + 1] = { "floor", Num(floor) }
    pairs_[#pairs_ + 1] = { "tier", Num(tier) }
    pairs_[#pairs_ + 1] = { "minTier", Num(rule.minTier) }
    pairs_[#pairs_ + 1] = { "whose", whose or "averages" }
    pairs_[#pairs_ + 1] = { "tfail", ExplainUtils.TraderFail(deal, margin, floor, tier or 0, rule.minTier or 0) }
    return Line(key, "verdict", Pairs(pairs_))
end

---The player's own trades of the item, as lines of its account (gsl-tradesdbg, 2026-12-07). James: "There's definitely
---some sort of issue with the trades ... You might need to add some debugging in order for me to show you the data";
---"When I do hard searches for items like that, you might also include trade data about it." His journal of the item
---(Trades.RecordsOf: each purchase and own sale, salvaged, caught live or the history's), his listings of it held now
---(MatchUtils.Listings), the matching over them (MatchUtils.Match: per item, so the same figures the Trades tab's
---matching over the whole journal gives the item) with the pairings, and the item's rows as the Trades tab shows them
---(MatchUtils.Kind, MatchUtils.Figures: their one writer). Lines, each `explain <key>: <kind> `:
---  trades  bought, sold, listings (counts), units (bought, sold, listed), began (the journal's start: its salvage),
---          backfilled, shown (of each list, how many are written: the newest TRADES_FULL)
---  P  a purchase, oldest first: b<n>, units, price, the trader's guild id, its minute, the history's event id (0: none),
---     the Fair Price for one when bought, where it came from (h the history's event, s salvaged: on its hour and before
---     the journal began, l caught live)
---  Q  an own sale, oldest first: s<n>, units, price, guild id, minute, event id, the Fair Price its listing was posted
---     with, when that listing was put up, where it came from (h the history's, s salvaged from a single sale)
---  O  a listing held now, oldest put up first: l<n>, units, price, guild id, when it was put up
---  M  a row of the Trades tab, newest first: its record, kind, units, price for one, state, units left, units listed,
---     cost, profit, units covered
---  X  a pairing: the sale or listing, then each purchase it took units of and how many (s1<b1:3; l3<b4:1+b5:1)
---At most TRADE_LINES lines. Asked of the game: nothing.
---@param key string
---@param now integer
---@return string[]
function Explain.TradeLines(key, now)
    local Trades, MatchUtils = GSL.Trades, GSL.MatchUtils
    if not (Trades and Trades.Ready() and MatchUtils) then
        return { Line(key, "trades", "bought=- sold=- (the journal is not set up)") }
    end
    local records = Trades.RecordsOf(key)
    local bought, sold = records.bought, records.sold
    local purchases, sales = MatchUtils.NewColumns(), MatchUtils.NewColumns()
    for _, r in ipairs(bought) do MatchUtils.Add(purchases, key, r.units, r.price, r.time) end
    for _, r in ipairs(sold) do MatchUtils.Add(sales, key, r.units, r.price, r.time) end
    -- His listings of the item, oldest put up first (the order Match gives them in).
    local all, order = MatchUtils.Listings(GSL.Store.Listed().guilds, now), {}
    for index = 1, all.n do
        if all.key[index] == key then order[#order + 1] = index end
    end
    table.sort(order, function(a, b)
        if all.time[a] ~= all.time[b] then return all.time[a] < all.time[b] end
        return a < b
    end)
    local listings = MatchUtils.NewColumns()
    listings.guild = {}
    for _, index in ipairs(order) do
        MatchUtils.Add(listings, key, all.units[index], all.price[index], all.time[index])
        listings.guild[listings.n] = all.guild[index]
    end
    local paired = {}
    local match = MatchUtils.Match(purchases, sales, GSL.DealsUtils.DEFAULT_KEEP_SHARE, listings, paired, Trades.HeldOf)     -- (the Trades tab's write-off too, gsl-trades2)
    local FULL = ExplainUtils.TRADES_FULL
    local began, EPOCH = Trades.Began() or 0, GSL.StoreUtils.EPOCH
    local unitsBought, unitsSold, unitsListed = 0, 0, 0
    local P, Q, O, M, X = {}, {}, {}, {}, {}
    for n, r in ipairs(bought) do
        unitsBought = unitsBought + r.units
        if n > #bought - FULL then
            local from = r.eventId > 0 and "h" or ((r.time <= began and (r.time - EPOCH) % 3600 == 0) and "s" or "l")
            P[#P + 1] = table.concat({ "b" .. n, Num(r.units), Num(r.price), Num(r.guildId), Num(r.time), Num(r.eventId), Num(r.fair), from }, ",")
        end
    end
    for n, r in ipairs(sold) do
        unitsSold = unitsSold + r.units
        if n > #sold - FULL then
            Q[#Q + 1] = table.concat({ "s" .. n, Num(r.units), Num(r.price), Num(r.guildId), Num(r.time), Num(r.eventId), Num(r.fair), Num(r.listedAt), r.eventId > 0 and "h" or "s" }, ",")
        end
    end
    for n = 1, listings.n do
        unitsListed = unitsListed + listings.units[n]
        if n > listings.n - FULL then
            O[#O + 1] = table.concat({ "l" .. n, Num(listings.units[n]), Num(listings.price[n]), Num(listings.guild[n]), Num(listings.time[n]) }, ",")
        end
    end
    -- The rows newest first, as Views.TradesRead walks the two kinds together (a purchase first only where newer).
    local p, s = purchases.n, sales.n
    while (p >= 1 or s >= 1) and #M < FULL do
        local form, index, ref
        if s < 1 or (p >= 1 and purchases.time[p] > sales.time[s]) then
            form, index, ref, p = "bought", p, "b" .. p, p - 1
        else
            form, index, ref, s = "sold", s, "s" .. s, s - 1
        end
        local cols = form == "bought" and purchases or sales
        local row = MatchUtils.Figures({ units = cols.units[index], price = cols.price[index] }, form, index, match)
        M[#M + 1] = table.concat({ ref, MatchUtils.Kind(form, index, match), Num(row.units), Num(row.each), row.state or "-", Num(row.left), Num(row.listed),
            Num(row.cost), Num(row.profit), Num(row.covered) }, ",")
    end
    for n = math.max(1, #paired - FULL + 1), #paired do
        local pair, took = paired[n], {}
        for at = 1, #pair, 2 do
            took[#took + 1] = "b" .. pair[at] .. ":" .. Num(pair[at + 1])
        end
        X[#X + 1] = (pair.sale and ("s" .. pair.sale) or ("l" .. pair.listing)) .. "<" .. table.concat(took, "+")
    end
    local lines = { Line(key, "trades", Pairs({ { "bought", Num(#bought) }, { "sold", Num(#sold) }, { "listings", Num(listings.n) },
        { "units", Num(unitsBought) .. "," .. Num(unitsSold) .. "," .. Num(unitsListed) }, { "began", Num(Trades.Began()) }, { "backfilled", Num(Trades.Backfilled()) },
        { "shown", Num(#P) .. "," .. Num(#Q) .. "," .. Num(#O) .. "," .. Num(#M) .. "," .. Num(#X) } })) }
    Packed(lines, key, "P", P)
    Packed(lines, key, "Q", Q)
    Packed(lines, key, "O", O)
    Packed(lines, key, "M", M)
    Packed(lines, key, "X", X)
    -- At most TRADE_LINES: the last lines go first (X, then M), and the head says how many went (`cut=`; the tradesdbg
    -- review's N2: its `shown=` counts what was made, so a cut said nothing).
    local cut = #lines - ExplainUtils.TRADE_LINES
    if cut > 0 then
        for _ = 1, cut do
            table.remove(lines)
        end
        lines[1] = lines[1] .. " cut=" .. cut
    end
    return lines
end

---The account of one item, as lines.
---@param target table { key, quality, name, gear }
---@param sales table[] the guilds' sales of it in the Days counted, newest first (GuildSalesLedgerSale)
---@param now integer
---@param stamp string
---@return string[]
function Explain.Lines(target, sales, now, stamp)
    local Finder, FinderUtils, StoreUtils, DealsUtils = GSL.Finder, GSL.FinderUtils, GSL.StoreUtils, GSL.DealsUtils
    local key = target.key
    local text = StoreUtils.ItemText(key, target.quality or 1, target.name or "")
    local itemLink = StoreUtils.LinkOfKey(key)
    local held = Finder.Readable()      -- (release (b): the store's view, as every surface reads it)
    local inHand = held and not held.updating
    local clock = inHand and held.at or now
    local shown = Finder.ItemPrice(text)
    local row = Finder.ItemRow(text)
    local steps = {}
    local read = Finder.ReadItem(text, clock, false, steps)
    local average = steps.average or {}
    local rule = steps.rule or {}
    local days = GSL.Fixed.tooltipDays
    local lines = {}
    local itemId = StoreUtils.ItemNumbers(text)
    -- (a) the item
    lines[#lines + 1] = Line(key, "item", Pairs({ { "id", Num(itemId) }, { "quality", Num(target.quality or 1) }, { "kind", target.gear and "gear" or "item" }, { "gear", target.gear or "-" },
        { "now", Num(now) }, { "clock", Num(clock) }, { "days", Num(days) }, { "from", shown.fromIndex and "index" or "read" }, { "stamp", stamp }, { "name", target.name or "-" } }))
    -- The listings read, cheapest first; the row's listing and the cheapest.
    local listings = steps.listings or {}
    table.sort(listings, function(a, b)
        if a[1] ~= b[1] then return a[1] < b[1] end
        return a[2] < b[2]
    end)
    local repEach, repStack, repAt = row and row.rep, row and row.repStack, row and row.repAt
    local lowEach, lowStack, lowAt = shown.lo or read.lo, shown.loStack or read.loStack, shown.loAt or read.loAt
    lines[#lines + 1] = Line(key, "rows", Pairs({ { "rep", repEach and (Num(repEach) .. "," .. Num(repStack) .. "," .. Num(repAt)) or "-" },
        { "low", lowEach and (Num(lowEach) .. "," .. Num(lowStack) .. "," .. Num(lowAt)) or "-" }, { "count", Num(row and row.count or read.count) } }))
    -- (b) the price, from its inputs to its result
    lines[#lines + 1] = Line(key, "price", Pairs({ { "shown", Num(shown.price) }, { "how", shown.how or "-" }, { "read", Num(read.price) }, { "readHow", read.how or "-" },
        { "average", Num(average.goes) }, { "tsc", Num(average.tsc) }, { "guild", Num(average.guild) }, { "guildSales", Num(average.sold) }, { "days", Num(days) },
        { "went", Num(average.went) }, { "goneCounted", Num(row and row.gone or nil) }, { "hasTsc", Bit(average.hasTsc) } }))
    lines[#lines + 1] = Line(key, "rule", Pairs({ { "n", Num(rule.n) }, { "b", Num(rule.b) }, { "w", Num(rule.w) }, { "wb", Num(rule.wb) }, { "aside", Bit(rule.aside) },
        { "m", Num(rule.m) }, { "qCount", Num(rule.qCount) }, { "q", Num(rule.q) }, { "qw", Num(rule.qw) }, { "wm", Num(rule.wm) }, { "skip", Num(rule.skip) },
        { "first", Num(rule.first) }, { "second", Num(rule.second) }, { "third", Num(rule.third) }, { "far", Num(rule.far) }, { "atQuarter", Num(rule.atQuarter) },
        -- (2026-12-06, fair-price: the known sales the rule took, the most the listings may lift the price to, and which bound that is.)
        { "sold", Num(rule.sold) }, { "ceiling", Num(rule.ceiling) }, { "bound", rule.bound or "-" },
        -- (2026-12-06, sales-first: the median of the known sales the price was anchored on, where it was.)
        { "anchor", Num(rule.anchor) },
        { "branch", rule.branch or "-" }, { "raw", Num(rule.raw) }, { "capped", Bit(rule.capped) }, { "result", Num(rule.result) }, { "how", rule.how or "-" },
        -- (gsl-writconf, 2026-12-07: the cheapest listing left unsold for days of an item its listings alone price, the
        -- most it goes for; such listings are no part of the line: FinderUtils, "listings left unsold".)
        { "unsold", Num(rule.unsold) } }))
    -- (c) the listings: their traders, the cheapest FULL in full (and the row's own), the rest by band
    local traders, order = {}, {}
    for _, one in ipairs(listings) do
        if not traders[one[3]] then
            traders[one[3]] = { one[4], one[6] }
            order[#order + 1] = one[3]
        end
    end
    table.sort(order)
    local items = {}
    for _, traderId in ipairs(order) do
        items[#items + 1] = Num(traderId) .. "," .. Num(traders[traderId][1]) .. "," .. Fixed(traders[traderId][2], 6)
    end
    local full, current, written = {}, 0, 0
    local bands = {}
    for index, one in ipairs(listings) do
        if one[7] then
            current = current + 1
        end
        local isRep = repEach and one[1] == repEach and one[2] == repStack and one[3] == repAt
        if index <= ExplainUtils.FULL or isRep then
            written = written + 1
            local age = FinderUtils.AgeOf(one[4], one[5]) or 0
            full[#full + 1] = table.concat({ Num(one[1]), Num(one[2]), Num(one[3]), Fixed(age / 86400, 5), Fixed(one[6], 6), Num(one[7]), Fixed((now - one[4]) / 3600, 3), Bit(one[7]) }, ",")
        else
            local band = ExplainUtils.BandOf(one[1], shown.price)
            local entry = bands[band] or { 0, 0, 0 }
            bands[band] = entry
            entry[1], entry[2], entry[3] = entry[1] + 1, entry[2] + (one[7] and 1 or 0), entry[3] + (one[7] or 0)
        end
    end
    lines[#lines + 1] = Line(key, "listings", Pairs({ { "n", Num(#listings) }, { "current", Num(current) }, { "traders", Num(#order) }, { "full", Num(written) }, { "weight", Num(steps.weight) } }))
    Packed(lines, key, "T", items)
    Packed(lines, key, "L", full)
    local bandItems = {}
    for index, share in ipairs(ExplainUtils.BANDS) do
        local entry = bands[index]
        if entry then
            bandItems[#bandItems + 1] = table.concat({ Num(math.floor(share * (shown.price or 0))), Num(entry[1]), Num(entry[2]), Num(entry[3]) }, ",")
        end
    end
    Packed(lines, key, "B", bandItems)
    -- (d) the known sales: the guilds' in the Days counted, and the listings gone
    local saleItems, restN, restUnits, restGold = {}, 0, 0, 0
    local oldestShown = nil
    -- (The storage rework: a sale older than 3 days, or beyond its item's newest 100, is kept in a line a
    -- day or a week, which Query.Sales hands on as a row with `line`: its lines, sales, units and gold are
    -- said as `folded`, and no single sale is made up for it.)
    local singles, foldedLines, foldedSales, foldedUnits, foldedGold = 0, 0, 0, 0, 0
    local foldItems = {}
    local wasGuild = nil     -- (the guilds' sales as 0.37.2's counts took them, of the sales this account holds: the `rate` line's `was=`)
    for _, sale in ipairs(sales) do
        local stack, price, at = sale[2], sale[3], sale[4]
        if sale.line then
            wasGuild = GSL.QueryUtils.CountAddLine(wasGuild, sale.line.sales or 0, sale.line.from, sale.line.to, now)
        elseif at then
            wasGuild = GSL.QueryUtils.CountAddSale(wasGuild, at, now)
        end
        if sale.line then
            foldedLines, foldedSales, foldedUnits, foldedGold = foldedLines + 1, foldedSales + (sale.line.sales or 0), foldedUnits + (sale.line.units or 0), foldedGold + (sale.line.gold or 0)
            -- (A line as it is: its sales, units and gold, and the stretch it is of, as hours ago.)
            foldItems[#foldItems + 1] = table.concat({ Num(sale.line.sales or 0), Num(sale.line.units or 0), Num(sale.line.gold or 0), ExplainUtils.HoursAgo(sale.line.from, now), ExplainUtils.HoursAgo(sale.line.to, now) }, ",")
        else
            singles = singles + 1
            if singles <= ExplainUtils.NEWEST then
                saleItems[#saleItems + 1] = Num(price / math.max(1, stack)) .. "," .. Num(stack) .. "," .. ExplainUtils.HoursAgo(at, now)
                oldestShown = at
            else
                restN, restUnits, restGold = restN + 1, restUnits + stack, restGold + price
            end
        end
    end
    lines[#lines + 1] = Line(key, "sales", Pairs({ { "n", Num(singles) }, { "shown", Num(#saleItems) },
        { "rest", restN > 0 and (Num(restN) .. "," .. Num(restUnits) .. "," .. Num(restGold) .. "," .. ExplainUtils.HoursAgo(oldestShown, now)) or "-" },
        { "folded", foldedLines > 0 and (Num(foldedLines) .. "," .. Num(foldedSales) .. "," .. Num(foldedUnits) .. "," .. Num(foldedGold)) or "-" } }))
    Packed(lines, key, "S", saleItems)
    Packed(lines, key, "F", foldItems)
    local gone, foldedGoings, foldedLikely, goneLineItems, wasGone = GoneOf(string.match(text, "^[^;]*"), now)
    local goneItems, likely = {}, 0
    for index, one in ipairs(gone) do
        if one[9] then
            likely = likely + 1
        end
        if index <= ExplainUtils.NEWEST then
            goneItems[#goneItems + 1] = table.concat({ Num(one[1]), Num(one[2]), ExplainUtils.HoursAgo(one[3], now), Num(one[4]), Num(one[5]), Num(one[6]), Num(one[7]), Bit(one[8]) }, ",")
        end
    end
    lines[#lines + 1] = Line(key, "gone", Pairs({ { "n", Num(#gone) }, { "likely", Num(likely) }, { "shown", Num(#goneItems) }, { "figure", Num(average.went) },
        { "folded", (foldedGoings + foldedLikely) > 0 and (Num(foldedGoings) .. "," .. Num(foldedLikely)) or "-" } }))
    Packed(lines, key, "G", goneItems)
    Packed(lines, key, "H", goneLineItems)
    -- (e) the sell rate (gsl-demand, 2026-12-07; the `pace` line through 0.37.2, whose counts are kept beside it as `was=` for one version)
    local paceAt = row and nil or read.pace
    local held_ = inHand and held or nil
    if held_ and held_.pace then
        local item = held_.byText[text]
        paceAt = item and held_.pace[item] or read.pace
    end
    local tier = row and row.tier or DealsUtils.Tier(paceAt)
    -- `perDay` what sells of it a day added up over the traders watched, `proven` what its `n` sales prove of that,
    -- `days` the stretch it is of (3 weighted, 28 flat; 0: no rate), `traders` those it is on offer at, `wait` the hours a
    -- competitively priced listing can expect at a busy trader; `rate` its parts as they are kept (r3,n3,r28,n28,carry,went,
    -- own,counted: QueryUtils.PaceRead), `read` the one item's read's, `guild` the guilds' sales' own, `gone` the listings
    -- gone that count; `watched` the traders of other guilds watched in 28 days, in 3, and the player's guilds; `newest`
    -- the guilds' newest sale. `was` the counts 0.37.2 read the pace from (24 hours, 3 days, and 7, 14, 28 days in tenths),
    -- of the guilds' sales this account holds and the goings at the traders whose scans are kept.
    local QueryUtils = GSL.QueryUtils
    local function Parts(pace)
        if not pace then
            return "-"
        end
        local r3, n3, r28, n28, carry, went, own, counted = QueryUtils.PaceRead(pace)
        return table.concat({ Num(r3), Num(n3), Num(r28), Num(n28), Num(carry), Num(went), Bit(own), Bit(counted) }, ",")
    end
    local function Counts(pace)
        if not pace then
            return "-"
        end
        local parts = {}
        for index = 1, #QueryUtils.PACE_DAYS do
            parts[index] = Num(QueryUtils.PaceCount(pace, index))
        end
        return table.concat(parts, ",")
    end
    local wait, rateN, perDay, proven, offer, rateDays = QueryUtils.PaceWait(paceAt)
    lines[#lines + 1] = Line(key, "rate", Pairs({ { "tier", Num(tier) }, { "perDay", Num(perDay) }, { "proven", Num(proven) }, { "n", Num(rateN) }, { "days", Num(rateDays) }, { "traders", Num(offer) },
        { "wait", Num(wait) }, { "rate", Parts(paceAt) }, { "read", Parts(read.pace) }, { "guild", Parts(steps.guildPace) }, { "gone", Parts(steps.gonePace) },
        { "watched", Num(QueryUtils.RATE.watched) .. "," .. Num(QueryUtils.RATE.recent) .. "," .. Num(QueryUtils.RATE.own) }, { "newest", ExplainUtils.HoursAgo(steps.guildNewest, now) },
        { "was", Counts(QueryUtils.CountSum(wasGuild, wasGone)) }, { "word", DealsUtils.TIER_WORDS[tier] or "-" } }))
    -- (f) the confidence and its parts
    local most, each_ = FinderUtils.CONF_MOST, FinderUtils.CONF_EACH
    local weight, sold = steps.weight or 0, average.sold or 0
    -- (`alone`: the price rests on listings alone, no average of its own, no TSC average and fewer than MIN_SOLD known
    -- sales, and the figure is held under FinderUtils.CONF_ALONE_MOST: gsl-writconf, 2026-12-07.)
    lines[#lines + 1] = Line(key, "conf", Pairs({ { "shown", Num(shown.conf) }, { "read", Num(read.conf) }, { "listW", Num(weight) }, { "sales", Num(sold) }, { "tsc", Bit(average.hasTsc) },
        { "parts", Num(each_ * math.min(weight, most)) .. "," .. Num(each_ * math.min(sold, most)) .. "," .. Num(average.hasTsc and FinderUtils.CONF_TSC or 0) },
        { "alone", Bit(FinderUtils.ListingsAlone(average.goes, average.hasTsc, sold)) },
        { "idxSales", Num(row and row.sales or nil) }, { "idxGone", Num(row and row.gone or nil) } }))
    -- (g) the verdicts, of the row's listing and of the cheapest
    if itemLink then
        if repEach then
            lines[#lines + 1] = VerdictLine(key, "rep", { repEach, repStack, repAt }, row, itemLink, target.name, target.quality, now)
        end
        if lowEach then
            lines[#lines + 1] = VerdictLine(key, "low", { lowEach, lowStack, lowAt }, row, itemLink, target.name, target.quality, now)
        end
    end
    -- (h) the flow (gsl-flowbuild, 2026-12-07): the wait at a price, NOW, the deal by flow and the price's speed, by
    -- Finder.FlowLines (the lines' making is there). They stand after the verdicts, and the cut below passes over them.
    local flowLines = Finder.FlowLines(lines, key, text, { shown = shown, steps = steps, pace = paceAt, sales = sales, now = now,
        rep = repEach and { repEach, repStack, repAt } or nil, low = lowEach and { lowEach, lowStack, lowAt } or nil, guildSales = row and row.sales or nil })
    -- At most MAX_LINES with the end line: the lists are cut first.
    while #lines > ExplainUtils.MAX_LINES - 1 do
        table.remove(lines, #lines - 3 - flowLines)
    end
    -- (i) his own trades of it (gsl-tradesdbg), after the cut: their own bound, TRADE_LINES.
    for _, line in ipairs(Explain.TradeLines(key, now)) do
        lines[#lines + 1] = line
    end
    lines[#lines + 1] = Line(key, "end", "lines=" .. (#lines + 1))
    return lines
end

---The player opened one item's Listings view or Sales view: its account to the log.
---@param target table|nil { key, quality, name, gear, item }
function Explain.Opened(target)
    -- (Through 0.37.3 only while the Log or the Detail log switch was on: Log is fixed on. The lean pass, 2026-12-07.)
    if not (target and target.key) then
        return
    end
    local key = target.key
    local stamp = StampOf()
    local trades = GSL.Trades and GSL.Trades.Stamp() or 0
    local listed = ListedOf(key)
    if key == lastKey and stamp == lastStamp and trades == lastTrades and listed == lastListed then
        GSL.Log("explain %s: unchanged since its account above (stamp %s)", key, stamp)
        return
    end
    lastKey, lastStamp, lastTrades, lastListed = key, stamp, trades, listed
    local now = GetTimeStamp()
    local wanted = { key = key, quality = target.quality, name = target.name, gear = target.gear }
    local function Write(sales)
        local lines, at = nil, 0
        GSL.Query.Enqueue({
            label = "an item's account",
            Step = function()
                if not lines then
                    lines = Explain.Lines(wanted, sales, now, stamp)
                    return false
                end
                for _ = 1, ExplainUtils.PER_STEP do
                    at = at + 1
                    if at > #lines then
                        return true
                    end
                    GSL.Log("%s", lines[at])
                end
                return at >= #lines
            end,
            Done = function() end,
        })
    end
    local position = target.item
    if position == nil and GSL.Finder.LedgerItem then
        position = GSL.Finder.LedgerItem(target)
    end
    if not position then
        Write({})
        return
    end
    local days = GSL.Fixed.tooltipDays
    GSL.Query.Sales({ since = now - days * 86400, item = position, sort = "newest", limit = 1000 }, nil, GSL.Guard("ExplainSales", function(rows)
        Write(rows or {})
    end))
end

function Explain.Reset()
    lastKey, lastStamp, lastTrades = nil, nil, nil
end

GSL.Explain = Explain

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("ExplainActions")
end
