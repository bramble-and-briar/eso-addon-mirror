-- GuildSalesLedgerViewsActions.lua
-- Views of the data the ledger already keeps (gsl-views, 2026-12-07): what reads the other modules.
--
-- The market depth view of one item, "By Price" (the views design's part P1). The owner, 2026-12-07:
-- "Something else that might be interesting with the flow rates and stuff is having different metrics about
-- the time of day or having a sort of market depth order book." And of consistency: "making sure all the
-- values are correct and the same everywhere".
--
-- ONE SOURCE. The page shows the very queue the wait counts: the item's flow as Finder.Flow reads it for the
-- Create Listing screen and the item's card (its `rows` and `line`), grouped into price steps
-- (ViewsUtils.DepthSteps). At each step the listings ahead and the wait are Finder.FlowAt's at the step's
-- lowest price, written by DealsUtils.FlowRows, the function that writes the Create Listing screen's "Sells in"
-- and "Ahead of it" rows: the same figure in the same words (test/views_depth.lua holds them equal). Fair
-- Price, what it goes for now, TSC's figure and the player's own price are read where every surface reads them
-- (Finder.Flow's `fair` and `now`, Tooltip.TscPrice, Listed.Standing) and marked on the rows of their steps.
-- No second way to work out a rate, a wait, what an item goes for now or a trader's traffic is made here.
--
-- MEMORY. Nothing is kept: the rows are made once from a flow the caller read once (TableActions asks as the
-- page is shown), some fourteen small tables at the most on the owner's items, let go with the page. Nothing
-- is asked of the game per listing, and nothing is saved.

local GSL = GuildSalesLedger
local ViewsUtils = GSL.ViewsUtils

---@class GuildSalesLedgerViews
local Views = {}

-- The words a mark has in the Marks column and beside a row.
Views.MARK = { FAIR = "Fair Price", NOW = "Now", NEAR = "Listed near", TSC = "TSC", MINE = "Yours" }

---The player's own prices of an item: the cheapest of his listings of it in each guild he may sell in, as the
---ledger read them off the game's list at that guild's store (Listed.Standing: nothing is asked of the game here).
---@param key string the item's key
---@param now integer
---@return number[] prices for one, each once
function Views.Mine(key, now)
    local mine, seen = {}, {}
    local Listed = GSL.Listed
    if not (key and Listed and Listed.Standing) then
        return mine
    end
    local ok, guilds = pcall(Listed.Standing, key, now)
    for _, guild in ipairs(ok and type(guilds) == "table" and guilds or {}) do
        local each = (guild.count or 0) > 0 and guild.each or nil
        if each and not seen[each] then
            seen[each] = true
            mine[#mine + 1] = each
        end
    end
    return mine
end

---@param flow table Finder.Flow's
---@param price number for one
---@return string wait the Create Listing screen's "Sells in" words at that price
---@return string ahead its "Ahead of it" words
---@return number|nil hours the wait itself
---@return number by those ahead by traffic
local function At(flow, price)
    local wait, ahead, cheaper, tied = GSL.Finder.FlowAt(flow, price)
    local rows = GSL.DealsUtils.FlowRows({ price = price, wait = wait, ahead = ahead, cheaper = cheaper, tied = tied, speed = flow.speed })
    return rows.wait[2], rows.ahead[2], wait, ahead
end

---One item's rows by price, of its flow in hand.
---@param flow table Finder.Flow's (read once by the caller)
---@param given table|nil { tsc: number|nil TSC's figure for one, mine: number[]|nil the player's own prices (Views.Mine), name: string|nil the item's name,
---  all: table[]|nil every listing kept of the item where the caller has them in hand (the page of each listing's rows: { price, stack }), allTotal: integer|nil how many they are in all }
---@return table depth { failed: true|nil (Views.DepthOfLink: the making threw; no row), rows = { { name, low, n, units, busy, traders, oldest (seconds|nil), ahead (by traffic), wait (hours|nil), aheadWords, waitWords, marks (the cell's words), words (beside the row), title, dearer } },
---  step, listings (those the wait counts), listed (every listing kept of the item; nil where not in hand), traders, fair, now, near (true: `now` is the listings' own clear price, no sale behind it), tsc }
function Views.Depth(flow, given)
    given = given or {}
    local MARK, QU = Views.MARK, GSL.QueryUtils
    local fair, now = flow.fair, flow.now
    local marks = {}
    if fair then
        marks[#marks + 1] = { MARK.FAIR, fair }
    end
    if now then
        -- (With too few sales for a recent side the flow's `now` is the listings' own clear price, which the
        -- card calls "the cheapest listings stand near": the flow build's review, F3. The same word here.)
        marks[#marks + 1] = { flow.recent and MARK.NOW or MARK.NEAR, now }
    end
    if given.tsc then
        marks[#marks + 1] = { MARK.TSC, given.tsc }
    end
    for _, each in ipairs(given.mine or {}) do
        marks[#marks + 1] = { MARK.MINE, each }
    end
    local steps, step = ViewsUtils.DepthSteps(flow.rows or {}, fair, marks, given.all)
    local depth = { rows = {}, step = step, listings = 0, traders = 0, fair = fair, now = now, near = now ~= nil and not flow.recent or nil, tsc = given.tsc,
        listed = given.all and (given.allTotal or #given.all) or nil }
    -- What counts in the wait, in words (the model's own rule, FinderUtils.IsCurrent; its two spans said in days): found
    -- in review, S2: the rows count the flow's line, the page of each listing every listing kept, and nothing said so.
    local FU = GSL.FinderUtils
    local counts = GSL.Fmt("the wait counts other sellers' listings scanned in the last %s, at or under the Fair Price or put up in the last %s", GSL.QueryUtils.Span(FU.FRESH_S), GSL.QueryUtils.Span(FU.YOUNG_S))
    local seen = {}
    for _, row in ipairs(flow.rows or {}) do
        if row[4] ~= nil and not seen[row[4]] then
            seen[row[4]], depth.traders = true, depth.traders + 1
        end
    end
    local itemName = given.name and given.name ~= "" and given.name or "It"
    for index, one in ipairs(steps) do
        local waitWords, aheadWords, wait, ahead = At(flow, one.low)
        local name = ViewsUtils.StepName(one.low)
        local cell, words = {}, {}
        if one.dearer then
            words[1] = GSL.Fmt("%d listing(s) (%s units) stand at %s or more, past %s times the Fair Price.", one.n, QU.Number(one.units), name, tostring(ViewsUtils.DEPTH.TOP))
        elseif one.beyond then
            words[1] = "Past where the dearer listings begin: the listings up here are counted together in the row before this one."
        elseif one.n > 0 then
            words[1] = GSL.Fmt("%d listing(s) (%s units) from %s to under %s, at %d trader(s); %d of them at busy traders.", one.n, QU.Number(one.units), name, ViewsUtils.StepName(one.low + step), one.traders, one.busy)
        else
            words[1] = GSL.Fmt((one.listed or 0) > 0 and "No listing that counts in the wait from %s to under %s." or "No listing from %s to under %s.", name, ViewsUtils.StepName(one.low + step))
        end
        if one.listed and one.listed ~= one.n and not one.beyond then
            words[#words + 1] = GSL.Fmt("%d listed here in all the scans kept; %d of them do not count in the wait (%s).", one.listed, math.max(0, one.listed - one.n), counts)
        end
        if not one.dearer then
            words[#words + 1] = GSL.Fmt("A new listing at %s: %s ahead; sells in %s, at a busy trader.", name, aheadWords, waitWords)
        end
        for _, mark in ipairs(one.marks) do
            cell[#cell + 1] = mark[1]
            if mark[1] == MARK.MINE then
                -- His own price stands where it stands, not at the step's edge: the same two figures at it.
                local mineWait, mineAhead = At(flow, mark[2])
                words[#words + 1] = GSL.Fmt("Yours at %s: %s ahead; sells in %s.", ViewsUtils.StepName(mark[2]), mineAhead, mineWait)
            else
                words[#words + 1] = GSL.Fmt("%s: %s.", mark[1], ViewsUtils.StepName(mark[2]))
            end
        end
        depth.listings = depth.listings + one.n
        depth.rows[index] = {
            name = one.dearer and (name .. " +") or name, title = GSL.Fmt("%s at %s", itemName, one.dearer and (name .. " or more") or name),
            low = one.low, n = one.n, units = one.units, busy = one.busy, traders = one.traders, listed = not one.beyond and one.listed or nil, beyond = one.beyond,
            oldest = one.oldest and one.oldest * 3600 or nil, ahead = ahead, wait = wait, aheadWords = aheadWords, waitWords = waitWords,
            marks = table.concat(cell, ", "), words = table.concat(words, "\n"), dearer = one.dearer,
        }
    end
    -- (Through 0.46.0 a line said in words where a new listing at the Fair Price would stand, `depth.where`, for the
    -- header's fourth line alone; it went with every line under the strip of tabs, gsl-tidy, 2026-12-07. Each row's own
    -- words say it of its step.)
    return depth
end

---One item's rows by price, read by its link: one read of its flow (Finder.FlowOfLink, as the Create Listing
---screen and the card ask it), then the rows. Never per row or per frame.
---@param itemLink string
---@param key string|nil the item's key (for the player's own listings of it)
---@param name string|nil
---@param onDone fun(depth: table) Views.Depth's
---@param all table[]|nil every listing kept of the item, where the caller has them in hand (Views.Depth's `given.all`)
---@param allTotal integer|nil how many they are in all
---@return boolean asked false where the item has no key or text to read by: nothing is called
function Views.DepthOfLink(itemLink, key, name, onDone, all, allTotal)
    local Finder = GSL.Finder
    if not (itemLink and Finder and Finder.FlowOfLink) then
        return false
    end
    return Finder.FlowOfLink(itemLink, function(flow)
        local okTsc, tsc = pcall(function() return GSL.Tooltip and GSL.Tooltip.TscPrice and GSL.Tooltip.TscPrice(itemLink) or nil end)
        -- A Lua error on a console is swallowed and ends the call chain it is in: the rows' making sits behind its own
        -- guard, so the caller is answered either way and its page is never left reading for ever.
        local ok, depth = GSL.SafeCall("ViewsDepth", Views.Depth, flow, { tsc = okTsc and type(tsc) == "number" and tsc > 0 and tsc or nil, mine = Views.Mine(key, GetTimeStamp()), name = name, all = all, allTotal = allTotal })
        onDone(ok and depth or { rows = {}, listings = 0, traders = 0, failed = true })
    end) == true
end

---What an empty page by price says: why there is no row.
---@param scans integer the trader scans kept
---@param failed boolean|nil the rows' making threw
---@return string
function Views.DepthEmptyText(scans, failed)
    if failed then
        return "The rows by price could not be made (the error is in the log). Each Listing shows the listings."
    end
    if scans == 0 then
        return GSL.FinderUtils.NO_SCANS_TEXT
    end
    return "No listing of it stands in the scans kept and it has no Fair Price yet, so there is no price to step from."
end

-- ---------------------------------------------------------------- Your Guilds (the views design's part P2a)
-- What each of the player's own guilds' traders sold and took. The owner, 2026-12-07: "Just different metrics that
-- would be interesting, because, again, we have a ton of data." HIS GUILDS' SALES ONLY, said so on the page, and it
-- FEEDS NO RATE, price or deal (the owner, 2026-12-07 about 03:40: "We don't want to rely too much on the guilds that I
-- happen to be a part of"): nothing reads what this works out but the page.
--   The figures are the ledger's own totals of a guild (Query.Items with that guild, the reader the old Items view
--   has): one sale a listing whatever its stack (his rule: "sales are about the listing, no matter how many are in the
--   stack."), a folded line by the share of it inside the stretch. Two readings a guild: the Days counted
--   (GSL.Fixed.tooltipDays, 7, as the tooltip and the card count) and everything the ledger keeps. Each is a job on
--   the add-on's queue, a few milliseconds a frame, one after the other; the totals of a reading are let go as it is
--   summed, and the rows (a guild each and one for all) are all that is held, for as long as the page shows them.
--   Nothing is asked of the game and nothing is saved.

---@param totals table QueryUtils' totals of one guild
---@return number sales listings sold
---@return number gold
local function SumOf(totals)
    local sales, gold = 0, 0
    for item, count in pairs(totals.count) do
        sales, gold = sales + count, gold + (totals.gold[item] or 0)
    end
    return sales, gold
end

---@param row table { name, sales, gold, salesKept, goldKept }
---@param days integer
---@return string the words beside the row
local function GuildWords(row, days)
    local QU, Each = GSL.QueryUtils, GSL.GoneUtils.TrafficNumber
    return GSL.Fmt("%s: %s listing(s) sold in the last %s for %s gold, about %s a day and %s gold a day.\nIn all the ledger keeps: %s sold for %s gold.\nWhat your own guilds' traders sold, your own sales among them. No price, rate or deal is read from this page.",
        row.name, QU.Number(math.floor(row.sales + 0.5)), QU.Span(days * 86400), QU.Gold(row.gold), Each(row.sales / days), QU.Gold(row.gold / days), QU.Number(math.floor(row.salesKept + 0.5)), QU.Gold(row.goldKept))
end

---The rows of Your Guilds, read: a guild of the player's a row, in the ledger's order, and one for all of them last.
---@param onJob (fun(job: table))|nil each reading as it is queued, for the caller to cancel (Query.Cancel)
---@param onProgress (fun(fraction: number))|nil
---@param onDone fun(rows: table[], summary: table) rows { guildId|nil, name, sales, gold (the days counted), salesKept, goldKept, days, words, all: true|nil }; summary { days, guilds, failed: true|nil (the adding up threw: no row) }
function Views.GuildsRead(onJob, onProgress, onDone)
    local Store, Query = GSL.Store, GSL.Query
    local ids = Store.GuildIds()
    local days = GSL.Fixed.tooltipDays
    local now = GetTimeStamp()
    local rows, index, kept = {}, 1, false
    local readings = math.max(1, #ids * 2)
    local function Next()
        local guildId = ids[index]
        if not guildId then
            -- (Behind its own guard, as each sum below: a Lua error on a console is swallowed and ends the call chain it
            -- is in, and the caller is answered either way, so its page is never left reading for ever.)
            local ok = GSL.SafeCall("ViewsGuildsAll", function()
                local all = { name = "All your guilds", all = true, sales = 0, gold = 0, salesKept = 0, goldKept = 0, days = days }
                for _, row in ipairs(rows) do
                    all.sales, all.gold, all.salesKept, all.goldKept = all.sales + row.sales, all.gold + row.gold, all.salesKept + row.salesKept, all.goldKept + row.goldKept
                    row.words = GuildWords(row, days)
                end
                if #rows > 0 then
                    all.words = GuildWords(all, days)
                    rows[#rows + 1] = all
                end
            end)
            onDone(ok and rows or {}, { days = days, guilds = #ids, failed = not ok or nil })
            return
        end
        local done = (index - 1) * 2 + (kept and 1 or 0)
        local job = Query.Items({ since = kept and 0 or (now - days * 86400), guildId = guildId }, onProgress and function(fraction)
            onProgress((done + fraction) / readings)
        end or nil, GSL.Guard("ViewsGuilds", function(totals)
            local ok = GSL.SafeCall("ViewsGuildsSum", function()
                local row = rows[index]
                if not row then
                    local record = Store.Record(guildId)
                    row = { guildId = guildId, name = type(record) == "table" and record.name or tostring(guildId), days = days }
                    rows[index] = row
                end
                if kept then
                    row.salesKept, row.goldKept = SumOf(totals)
                    index, kept = index + 1, false
                else
                    row.sales, row.gold = SumOf(totals)
                    kept = true
                end
            end)
            if not ok then
                onDone({}, { days = days, guilds = #ids, failed = true })
                return
            end
            Next()
        end))
        if onJob then
            onJob(job)
        end
    end
    Next()
end

-- ---------------------------------------------------------------- Trades (gsl-trades, card 3, 2026-12-07)
-- The owner, 2026-12-07: "It would just be good to start tracking our data and to have a trade screen so we can see
-- the stuff that we've sold in the past"; "I can see what I bought but haven't listed yet too"; and (round 2, card B2,
-- the plan's E10) "see our own past purchases, too, like whether or not we resold something ... if all three are
-- checked, then we would show all three of them in the same list." The Trades tab's rows: his purchases and his own
-- sales from the journal (GSL.Trades) in one list, each with the matching's figures (GSL.MatchUtils: sales to purchases
-- by item, oldest purchase first). A row is of one kind of three that do not overlap
-- (TableUtils.TRADE_KINDS): a purchase (bought); an own sale a purchase covers wholly or in part (flip); an own sale no
-- purchase covers (sold). With all three ticked a flip stands once and the purchase it came from as its own row.
--   ONE JOB on the add-on's queue: the whole journal into the matching's columns (a place's item read once, from the
--   journal's own list), one Match, then the rows of the kinds ticked, both columns
--   walked newest first together, up to the cap. The matching is kept for the showing while the journal stands
--   (`spec.held`, Trades.Stamp), so a tick or a word makes rows only; built, it took 4.59 MB and 48 ms at the
--   journal's cap with the JIT off (the review's probe), gated by Views.TRADES_ROOM_MB.
--   Nothing is asked of the game: names and qualities are the journal's, the keep share the ledger's one figure
--   (DealsUtils.DEFAULT_KEEP_SHARE, as Finder uses it), the listings the saved `listed` rows. A row is a table only
--   for the rows the page holds; its words beside it are made when the cursor comes to it (Views.TradeWords).
--   Each row has its kind, its price for one (`each`: a sale's or a flip's net, a purchase's price paid), the Fair
--   Price of its time and a sale's time put up as the journal holds them, and what the item goes for now (`fairNow`):
--   the Market's index's (Finder.PriceAt, the figure the tooltip and the Create Listing screen read where it is in
--   hand; asked once an item a reading, nothing asked of the game), none where the index is not in hand or holds no
--   price of it (gsl-trades round 2, the plan's E3, E4: the index is never built for this page). Its `cost`, `profit`
--   and `percent` are a flip's covered units' or a purchase's units resold (MatchUtils' resoldCost, resoldProfit).
-- Offline tests only (test/trades_tab.lua, test/trades_ticks.lua); not seen on a console.

-- The order a purchase's State goes in: TableUtils.STATE_ORDER.

-- What building the matching takes at the journal's cap: 4.59 MB allocated and 48 ms in one step with luajit's JIT off
-- (the review's probe, 12,000 a kind, 2,000 items), about 2 MB of it held while the table is up. Not begun within this
-- of the 90 MB the game switches every add-on off at (Finder.NoRoom: two collections first); the page says so.
Views.TRADES_ROOM_MB = 5

---Read the Trades tab's rows: one job on the queue (Query.Enqueue), its Done answering the caller either way.
---The matching over the whole journal is built once a showing and kept in `spec.held` (the caller's, let go as its page
---hides) while the journal stands as it was (Trades.Stamp): a tick or a word then makes rows from it, and
---the journal is not walked or matched again (the review of card 3, SF4: through its first commit every reading built
---it anew, 4.59 MB a time at the cap). His listings are read with it, so a purchase's state is of the listings as they
---stood when the page was first read in that showing.
---@param spec table { kinds: string[]|nil (the kinds ticked, TableUtils.TRADE_KINDS'; none: every one), words: string[]|nil (the search box's), limit: integer|nil (the row cap), held: table|nil (the matching kept between readings), since: integer|nil (a row's own time at or after it; nil: every time) }
---@param onProgress (fun(fraction: number))|nil
---@param onDone fun(rows: table[], summary: table) rows newest first; summary { total (the records of the kinds ticked that match the words and fall in `since`), all (the same at any time), held (the records the journal keeps), began (when the journal began; nil where unknown), failed: true|nil, noRoom: string|nil }
---@return table job for Query.Cancel
function Views.TradesRead(spec, onProgress, onDone)
    local Trades, MatchUtils, DealsUtils, QueryUtils = GSL.Trades, GSL.MatchUtils, GSL.DealsUtils, GSL.QueryUtils
    local job = { label = "trades" }
    ---@return integer the records the journal keeps, of both kinds
    local function Held()
        return Trades.Count("bought") + Trades.Count("sold")
    end
    ---The matching over the whole journal, into `held`: each kind's columns oldest first (the journal is walked newest
    ---first) with the record's item and guild places beside each index, each place's item and guild read once.
    local function Build(held, now)
        local items, guilds = {}, {}
        local function ItemOf(place)
            local item = items[place]
            if not item then
                local key, quality, name = Trades.ItemAt(place)
                name = name or ""
                item = { key = key, quality = quality or 1, name = name, lower = string.lower(name) }
                items[place] = item
            end
            return item
        end
        local columns, places = {}, {}
        for _, kind in ipairs({ "bought", "sold" }) do
            -- (The Fair Price of its time and a sale's time put up beside each index, 0 where none is known: dense
            -- arrays, 8 bytes a record a figure, 288 KB at the journal's cap for the three.)
            local item, guild, units, price, time, fair, listed = {}, {}, {}, {}, {}, {}, {}
            local sold = kind == "sold"
            Trades.EachRecord(kind, nil, nil, function(i, g, u, p, t, _e, f, l)
                local n = #item + 1
                item[n], guild[n], units[n], price[n], time[n], fair[n] = i, g, u, p, t, f or 0
                if sold then
                    listed[n] = l or 0
                end
            end)
            local cols, itemAt, guildAt, fairAt, listedAt = MatchUtils.NewColumns(), {}, {}, {}, sold and {} or nil
            for n = #item, 1, -1 do
                if MatchUtils.Add(cols, ItemOf(item[n]).key, units[n], price[n], time[n]) then
                    itemAt[cols.n], guildAt[cols.n], fairAt[cols.n] = item[n], guild[n], fair[n]
                    if listedAt then
                        listedAt[cols.n] = listed[n]
                    end
                end
            end
            columns[kind], places[kind] = cols, { item = itemAt, guild = guildAt, fair = fairAt, listed = listedAt }
        end
        -- (What he holds of an item, asked of the game once a showing for an item with units bought and not sold:
        -- the units beyond it and his listings are written off, MatchUtils.Match's `held`, gsl-trades2.)
        local counted = {}      -- (what the game said he holds, by key, kept for the log line below: asked once an item)
        local function HeldOf(key)
            local have = Trades.HeldOf(key)
            counted[key] = have == nil and "nothing it can say" or have
            return have
        end
        held.match = MatchUtils.Match(columns.bought, columns.sold, DealsUtils.DEFAULT_KEEP_SHARE, MatchUtils.Listings(GSL.Store.Listed().guilds, now), nil, HeldOf)
        -- One line a matching says what was written off, the units gone against what the game counts held: his export
        -- then settles what no run off the console can, whether the game counts an item by the link made from its key
        -- (the review's S3: a crafted stackable might count 0 and read Gone while he holds it) and what sits on another
        -- character or in the mail (S2). James, 2026-12-08: "the most helpful thing is probably running it in the game
        -- with good stint logs, so you can see what's happening from a real runtime."
        do
            local bought, gone, itemAt = columns.bought, held.match.gone, places.bought.item
            local byKey, nameOf, keys, units = {}, {}, 0, 0
            for index = 1, bought.n do
                local off = gone and gone[index] or 0
                if off > 0 then
                    local key = bought.key[index]
                    if not byKey[key] then
                        byKey[key], nameOf[key], keys = 0, ItemOf(itemAt[index]).name, keys + 1
                    end
                    byKey[key], units = byKey[key] + off, units + off
                end
            end
            if keys > 0 then
                local parts, said = {}, 0
                for key, off in pairs(byKey) do
                    if said < 8 then
                        said = said + 1
                        parts[said] = GSL.Fmt("%s (%s): %d gone, the game counts %s held", tostring(nameOf[key]), tostring(key), off, tostring(counted[key]))
                    end
                end
                GSL.Log("trades: read Gone: %d unit(s) of %d item(s) bought and neither sold nor listed beyond what the game counts held: %s%s",
                    units, keys, table.concat(parts, "; "), keys > said and "; and more" or "")
            else
                GSL.Log("trades: read Gone: none (the game counts held every unit bought and neither sold nor listed, or cannot say)")
            end
        end
        held.columns, held.places, held.items, held.guilds, held.ItemOf = columns, places, items, guilds, ItemOf
        held.stamp = Trades.Stamp()
    end
    job.Step = function()
        local now = GetTimeStamp()
        local held = spec.held or {}
        if held.stamp ~= Trades.Stamp() or not held.match then
            for field in pairs(held) do
                held[field] = nil       -- the old matching let go before the new is built
            end
            local used = GSL.Finder.NoRoom(Views.TRADES_ROOM_MB)
            if used then
                job.rows = {}
                job.summary = { total = 0, held = Held(), began = Trades.Began(),
                    noRoom = GSL.Fmt("Add-on memory is at %d of the 90 MB the game switches every add-on off at, so your trades are not read. Close the game and start it again (a UI reload gives little back), then open Trades.", math.floor(used + 0.5)) }
                return true
            end
            Build(held, now)
        end
        local words, limit = spec.words, spec.limit or math.huge
        local match, ItemOf = held.match, held.ItemOf
        -- (No totals: the line under the title that said them, spent, net and profit over everything the journal keeps
        -- with the matching an estimate, went with every line under the strip of tabs (gsl-tidy; James, 2026-12-07: "We
        -- have found, we have covers, we have totals, and we have matching up there, but I don't really want to see any
        -- of that stuff"). MatchUtils.Totals over everything kept stood here through 0.46.0, for that line alone.)
        local shown, guilds = {}, held.guilds
        local rows, total, all = {}, 0, 0
        local since = spec.since       -- (how far back, gsl-trades2: a row's own time at or after it; nil: all)
        -- What each item goes for now, the Market's index's where it is in hand (Finder.PriceAt): once an item a reading.
        local fairNow, PriceAt = {}, GSL.Finder and GSL.Finder.PriceAt
        local function FairNow(itemPlace, item)
            local fair = fairNow[itemPlace]
            if fair == nil then
                fair = PriceAt and item.key and PriceAt(GSL.StoreUtils.ItemText(item.key, item.quality, item.name)) or false
                fairNow[itemPlace] = fair
            end
            return fair or nil
        end
        local function GuildOf(guildPlace)
            local guild = guilds[guildPlace]
            if not guild then
                local _id, said = Trades.GuildAt(guildPlace)
                guild = said or ""
                guilds[guildPlace] = guild
            end
            return guild
        end
        local function Shown(itemPlace, item)
            local show = shown[itemPlace]
            if show == nil then
                show = words == nil or QueryUtils.NameMatches(item.lower, words)
                shown[itemPlace] = show
            end
            return show
        end
        ---One record a row: a purchase (`bought`), or an own sale, a flip where the matching gives it a cost.
        local function Row(form, index, kind)
            local cols, place = held.columns[form], held.places[form]
            local itemPlace = place.item[index]
            local item = ItemOf(itemPlace)
            local fair = place.fair[index]
            local row = { kind = kind, key = item.key, quality = item.quality, name = item.name, units = cols.units[index], price = cols.price[index], time = cols.time[index],
                guild = GuildOf(place.guild[index]), fairNow = FairNow(itemPlace, item), fairThen = fair > 0 and fair or nil }
            if form == "sold" then
                local listed = place.listed[index]
                row.listedAt = listed > 0 and listed or nil
            end
            -- (The matching's figures by their one writer, MatchUtils.Figures: an item's account in the log writes the
            -- same, gsl-tradesdbg.)
            return MatchUtils.Figures(row, form, index, match)
        end
        -- The kinds ticked (none: every one), both columns walked newest first together, a row a record of a kind
        -- ticked whose item's name holds the words; row tables only under the cap.
        local want = { bought = false, sold = false, flip = false }
        for _, kind in ipairs(spec.kinds or {}) do
            want[kind] = true
        end
        if not (want.bought or want.sold or want.flip) then
            want.bought, want.sold, want.flip = true, true, true
        end
        local pCols, sCols = held.columns.bought, held.columns.sold
        local p, s = pCols.n, sCols.n
        while p >= 1 or s >= 1 do
            local form, index
            if s < 1 or (p >= 1 and pCols.time[p] > sCols.time[s]) then
                form, index, p = "bought", p, p - 1
            else
                form, index, s = "sold", s, s - 1
            end
            local kind = MatchUtils.Kind(form, index, match)
            if want[kind] and Shown(held.places[form].item[index], ItemOf(held.places[form].item[index])) then
                all = all + 1
                if not since or (form == "bought" and pCols or sCols).time[index] >= since then
                    total = total + 1
                    if #rows < limit then
                        rows[#rows + 1] = Row(form, index, kind)
                    end
                end
            end
        end
        job.rows = rows
        job.summary = { total = total, all = all, held = Held(), began = Trades.Began() }
        if onProgress then
            onProgress(1)
        end
        return true
    end
    job.Done = function(_job, failed)
        if job.cancelled then
            return
        end
        if failed or not job.rows then
            if spec.held then
                for field in pairs(spec.held) do
                    spec.held[field] = nil      -- a matching half built by a step that threw is not kept
                end
            end
            onDone({}, { total = 0, held = Held(), began = Trades.Began(), failed = true })
            return
        end
        onDone(job.rows, job.summary)
    end
    return GSL.Query.Enqueue(job)
end

---The lines of the price of its time and now (gsl-trades round 2, the plan's E5 and E9; the owner, 2026-12-07: "I am
---curious about the price at the time that we listed it, the current price, and how much under that price we listed it
---for"): what it was listed at or paid for one, with the Fair Price for one when it was listed or bought and how far
---under or over that it was (QueryUtils.Against) where the journal holds that figure; the Fair Price now where one is in
---hand; a sale's time its listing was up where a listing was matched to it. A figure the record does not hold is left
---out, never guessed.
---@param form string "sold" or "bought"
---@param row table
---@param fairNow number|nil
---A function of the one record alone (its `units`, `price`, `time`, `fairThen`, `listedAt`), for any page of trades.
---@return string[] lines
function Views.TradeTimeLines(form, row, fairNow)
    local QU = GSL.QueryUtils
    local lines = {}
    local each = row.units > 0 and row.price / row.units or nil
    if each then
        local head = form == "sold" and "Listed at %s each" or "Paid %s each"
        if row.fairThen then
            lines[#lines + 1] = GSL.Fmt(head .. "; Fair Price when %s: %s (%s).", QU.Gold(each), form == "sold" and "listed" or "bought", QU.Gold(row.fairThen), QU.Against(each, row.fairThen))
        elseif form == "sold" then
            lines[#lines + 1] = GSL.Fmt(head .. ".", QU.Gold(each))
        end
    end
    if fairNow then
        lines[#lines + 1] = GSL.Fmt("Fair Price now: %s.", QU.Gold(fairNow))
    end
    if form == "sold" and row.listedAt then
        -- (When it was put up is read off the listing's expiry, the last posting where it was taken down and put up
        -- anew: "about".)
        lines[#lines + 1] = GSL.Fmt("Listed about %s before it sold.", QU.SpanHours(math.max(0, row.time - row.listedAt)))
    end
    return lines
end

---The words beside a row of the Trades tab, under the item's own tooltip: made when the cursor comes to the row.
---@param form string "sold" or "bought"
---@param row table a row of Views.TradesRead's
---@param now integer
---@param fairNow number|nil what the item goes for now, as the tooltip reads it (Tooltip.FairPrice); nil: none in hand
---@return string
function Views.TradeWords(form, row, now, fairNow)
    local QU = GSL.QueryUtils
    local when = QU.Ago(math.max(0, now - row.time))
    local times = table.concat(Views.TradeTimeLines(form, row, fairNow), "\n")
    times = times ~= "" and ("\n" .. times) or ""
    if form == "bought" then
        local said = GSL.Fmt("Bought %s for %s (%s each) at %s, %s.", QU.Number(row.units), QU.Gold(row.price), QU.Gold(row.each or 0), row.guild ~= "" and (row.guild .. "'s trader") or "a guild trader", when) .. times
        local state = GSL.MatchUtils.STATE_WORDS[row.state] or ""
        if row.state == GSL.MatchUtils.STATE.SOLD then
            return said .. "\nEvery unit of it sold, as the matching counts your sales of the item, oldest purchase first."
        end
        -- (Units written off, gone from his hands unseen, are not left: MatchUtils.Match's `held`, gsl-trades2 review S1.)
        local gone = row.gone or 0
        local goneWords = gone > 0 and GSL.Fmt("\n%s not with you nor listed: gone from your hands some way the ledger does not see (used, mailed, a sale it missed).", QU.Number(gone)) or ""
        if row.state == GSL.MatchUtils.STATE.GONE then
            return said .. goneWords
        end
        return GSL.Fmt("%s\n%s left: %s (%s of them in your listings).%s\nAn estimate: your sales of the item are matched to your purchases, oldest purchase first.", said, QU.Number((row.left or 0) - gone), state, QU.Number(row.listed or 0), goneWords)
    end
    local said = GSL.Fmt("Sold %s for %s in %s, %s.\nAfter the guild's fees: %s.", QU.Number(row.units), QU.Gold(row.price), row.guild ~= "" and row.guild or "a guild of yours", when, QU.Gold(row.net or 0)) .. times
    if not row.cost then
        return said .. "\nNo purchase of yours before it covers it: no cost or profit is counted."
    end
    local of = row.covered < row.units and GSL.Fmt(" (%s of its %s)", QU.Number(row.covered), QU.Number(row.units)) or ""
    return GSL.Fmt("%s\nBought before it%s for %s: profit %s on %s, %s.\nAn estimate: matched to your purchases of the item, oldest purchase first.", said, of, QU.Gold(row.cost), QU.SignedGold(row.profit), QU.Gold(row.coveredNet or row.net), QU.Percent(row.percent))
end

GSL.Views = Views

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("ViewsActions")
end
