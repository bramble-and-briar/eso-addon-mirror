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
---  step, listings (those the wait counts), listed (every listing kept of the item; nil where not in hand), traders, fair, now, near (true: `now` is the listings' own clear price, no sale behind it), tsc, where: string|nil (where a new listing at Fair Price would stand, in words) }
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
    local counts = GSL.Fmt("the wait counts other sellers' listings scanned in the last %d days, at or under the Fair Price or put up in the last %d days", math.floor(FU.FRESH_S / 86400 + 0.5), math.floor(FU.YOUNG_S / 86400 + 0.5))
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
    if fair then
        -- A line that says in words where a new listing would stand (a call made for the owner: the header's fourth line).
        local waitWords, aheadWords = At(flow, fair)
        depth.where = GSL.Fmt("at Fair Price: %s ahead, sells in %s", aheadWords, waitWords)
    end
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
    return GSL.Fmt("%s: %s listing(s) sold in the last %d days for %s gold, about %s a day and %s gold a day.\nIn all the ledger keeps: %s sold for %s gold.\nWhat your own guilds' traders sold, your own sales among them. No price, rate or deal is read from this page.",
        row.name, QU.Number(math.floor(row.sales + 0.5)), days, QU.Gold(row.gold), Each(row.sales / days), QU.Gold(row.gold / days), QU.Number(math.floor(row.salesKept + 0.5)), QU.Gold(row.goldKept))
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

GSL.Views = Views
