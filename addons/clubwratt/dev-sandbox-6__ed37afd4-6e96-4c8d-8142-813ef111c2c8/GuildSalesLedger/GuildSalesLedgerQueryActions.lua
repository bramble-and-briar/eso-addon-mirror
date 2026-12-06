-- GuildSalesLedgerQueryActions.lua: readings of the ledger, spread over frames.
--
-- One queue of jobs, one job stepped at a time, a few milliseconds a frame: the totals behind
-- the tooltip lines, the ledger screen's lists, and the upkeep (dropping old sales, renumbering
-- the item list once many of its items have no sale left). Running them one after another means
-- no job ever reads blocks another is replacing.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local Item = GSL.Item
local Store = GSL.Store
local QueryUtils = GSL.QueryUtils

local Query = {}

local UPDATE_NAME = GSL.name .. "_Jobs"
local FRAME_BUDGET_MS = 4
-- While the screen waits on a job (`urgent`: a table saying "Reading"), every job ahead of it and
-- the job itself get this much of a frame. A reading of every scan was 12 to 15 s at 4 ms a
-- frame, of which the work was a second and a half (the user's logs, 2026-12-05: "that initial
-- scan takes a while"); a menu is up, and a frame a third longer is not seen in it.
local URGENT_BUDGET_MS = 12
local BLOCKS_PER_FRAME = 25          -- about 2,000 sales, whatever the clock says
local STATS_MAX_AGE_S = 3600         -- the tooltip's stretch moves with the clock: read again after this
local RENUMBER_MIN_UNUSED = 500      -- items without a sale left before a renumbering is worth it
local RENUMBER_MIN_SHARE = 0.3

---@type GuildSalesLedgerJob[]
local queue = {}
local ticking = false

local BY_ID_LOG_LIMIT = 10           -- matches by item id written to the log per UI load

---@type GuildSalesLedgerTotals|nil
local stats = nil       -- totals over the tooltip's first stretch (the Days counted)
---@type GuildSalesLedgerWide[]
local wide = {}         -- units and gold over the wider stretches (30 days; everything kept where Keep is longer)
local wideReady = false -- false while they are being read again: their lists are emptied and filled in place
local byIdLogged = 0
local statsSince = 0
local statsBuiltAt = 0
local statsJob = nil
local statsStale = false -- a sale arrived, or the setting changed, while the totals were being read
local HOUR_OLD = "an hour old"  -- the reason of a reading that changes nothing but the hour
local CHANGED_WHILE_READING = "changed while reading"    -- nor does this one, but for the sale that came in
local revision = 0      -- Query.Revision
local salesAdded = 0    -- Query.SalesAdded

local function Now()
    return GetTimeStamp()
end

-- A reading of the scans leaves megabytes of strings and tables the game's collector does not
-- come for until much later (the user's logs, 2026-12-05: a reading of the deals took the add-on
-- pool from 66 to 79 MB, two of the market from 77 to 86, with the game's own warning at 70 and
-- the add-ons switched off at 100). So where a job has made the pool grow, one collection: when
-- it ends from COLLECT_AFTER_MB, and while it runs from COLLECT_DURING_MB (which bounds the
-- peak of a long one). The log has the figures before and after, and what the collection cost.
local COLLECT_AFTER_MB = 2
local COLLECT_DURING_MB = 6
local LOOK_EVERY_FRAMES = 30

---@param job GuildSalesLedgerJob
---@param fromMb number the growth of the pool, since the job began or its last collection, a collection is worth
---@param when string for the log
local function Tidy(job, fromMb, when)
    local used = GSL.PoolMb()
    if not (used and job.poolMb) or used - job.poolMb < fromMb then
        return
    end
    local startedMs = GetGameTimeMilliseconds()
    pcall(collectgarbage, "collect")
    local after = GSL.PoolMb() or used
    GSL.Count("collections")
    GSL.Log("memory: %s \"%s\" the add-on pool was at %.2f MB (%.2f before it); %.2f after a collection of %d ms", when, tostring(job.label), used, job.poolMb, after,
        GetGameTimeMilliseconds() - startedMs)
    job.poolMb = after
end

local function Tick()
    local job = queue[1]
    if not job then
        EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
        ticking = false
        return
    end
    local finished, failed = true, false
    if not job.cancelled then
        if job.poolMb == nil then
            job.poolMb, job.frames = GSL.PoolMb() or false, 0
        end
        local budget = FRAME_BUDGET_MS
        for _, waiting in ipairs(queue) do
            if waiting.urgent and not waiting.cancelled then
                budget = URGENT_BUDGET_MS
                break
            end
        end
        local ok, result = GSL.SafeCall("Job " .. tostring(job.label), job.Step, job, GetGameTimeMilliseconds() + budget)
        finished, failed = (not ok) or result == true, not ok
        job.frames = job.frames + 1
        if not finished and job.frames % LOOK_EVERY_FRAMES == 0 then
            Tidy(job, COLLECT_DURING_MB, "during")
        end
    end
    if finished then
        table.remove(queue, 1)
        if job.Done then
            GSL.SafeCall("JobDone " .. tostring(job.label), job.Done, job, failed or job.cancelled == true)
        end
        Tidy(job, COLLECT_AFTER_MB, "after")
    end
end

---Put a job at the end of the queue.
---@param job GuildSalesLedgerJob
---@return GuildSalesLedgerJob
function Query.Enqueue(job)
    queue[#queue + 1] = job
    if not ticking then
        ticking = true
        EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 0, Tick)
    end
    return job
end

---Stop a job: it is not stepped again, and its Done hears that it was dropped.
---@param job GuildSalesLedgerJob|nil
function Query.Cancel(job)
    if job then
        job.cancelled = true
    end
end

---@return integer jobs waiting or running
function Query.Pending()
    return #queue
end

---Walk blocks until the frame's share is used up.
---@param cursor table QueryUtils.NewCursor's
---@param deadlineMs integer
---@param eachBlock fun(guildId: integer, block: string, blockIndex: integer)
---@return boolean finished every block has been read
local function WalkBlocks(cursor, deadlineMs, eachBlock)
    for _ = 1, BLOCKS_PER_FRAME do
        local guildId, block, blockIndex = QueryUtils.NextBlock(cursor, Store.Record)
        if not guildId then
            return true
        end
        eachBlock(guildId, block, blockIndex)
        if GetGameTimeMilliseconds() >= deadlineMs then
            return false
        end
    end
    return false
end

local function TotalBlocks(guildIds)
    local blocks = 0
    for _, guildId in ipairs(guildIds) do
        local record = Store.Record(guildId)
        blocks = blocks + (record and #record.blocks or 0)
    end
    return blocks
end

local function Fraction(cursor, totalBlocks)
    if totalBlocks <= 0 then
        return 1
    end
    return math.min(1, cursor.read / totalBlocks)
end

-- ---------------------------------------------------------------- the tooltip's totals

---@return GuildSalesLedgerTotals|nil totals over the tooltip's stretch; nil until first read
---@return integer since where that stretch begins (seconds since 1970)
function Query.Stats()
    return stats, statsSince
end

---@return GuildSalesLedgerWide[] units and gold over the tooltip's wider stretches, shortest first
function Query.Wide()
    return wide
end

---Where the ledger holds an item. One place for most: the one its key names. Where the item's
---id alone says what it is (Item.IdSaysItem) and the ledger holds that id under another key than
---the link's, or under several, every place of the id counts: the game writes the subtype and
---level of such a link differently from one source to the next, so a vendor's link of a
---furnishing need not be the link it was sold under.
---@param itemLink string
---@return integer[]|nil positions nil where the ledger does not hold the item
function Query.Positions(itemLink)
    local key, itemId, piece = Item.KeyOfLink(itemLink)
    if not key then
        return nil
    end
    local exact = Store.FindItem(key, itemId)
    local held = Store.HeldUnderId(itemId)
    if held == nil then
        return nil
    end
    if piece or held == exact or not Item.IdSaysItem(itemLink) then
        return exact and { exact } or nil
    end
    GSL.Count(exact and "itemsInSeveralForms" or "itemsMatchedById")
    if byIdLogged < BY_ID_LOG_LIMIT then
        byIdLogged = byIdLogged + 1
        local first = type(held) == "number" and held or held[1]
        GSL.Log("item %s is held as %s%s: matched by its id", key, tostring(Store.Item(first)), type(held) == "table" and GSL.Fmt(" and %d more", #held - 1) or "")
    end
    if type(held) == "number" then
        return { held }
    end
    return held
end

---An item's figures over the tooltip's stretches.
---@param itemLink string
---@return GuildSalesLedgerFigures|nil nil until the totals are read, and for an item the ledger never saw sold
function Query.FiguresOf(itemLink)
    if not stats then
        return nil
    end
    local positions = Query.Positions(itemLink)
    if not positions then
        return nil
    end
    return QueryUtils.Figures(stats, wideReady and wide or nil, positions)
end

---When the guilds' second-newest sale of an item was: what its pace is read from (DealsUtils.Tier).
---@param itemLink string
---@return integer|nil seconds since 1970; nil where fewer than two sales of it are kept
function Query.Pace(itemLink)
    local figures = Query.FiguresOf(itemLink)
    return figures and figures.second or nil
end

---The guilds' average for one over the tooltip's first stretch, and the sales behind it.
---@param itemLink string
---@return number|nil average nil where the guilds sold none in the stretch
---@return integer sales
---@return integer|nil second when their second-newest sale of it was, whatever its age (the item's pace: DealsUtils.Tier)
function Query.GuildAverage(itemLink)
    local figures = Query.FiguresOf(itemLink)
    if not figures or figures.count <= 0 or figures.units <= 0 then
        return nil, 0, figures and figures.second or nil
    end
    return figures.gold / figures.units, figures.count, figures.second
end

---@return integer a number that moves when the averages deals are judged by have: the totals were
---read afresh for another reason than their age (the Days counted changed, sales were dropped)
function Query.Revision()
    return revision
end

---@return integer the sales added to the ledger since the UI loaded: each moves an average a little
function Query.SalesAdded()
    return salesAdded
end

---Read the tooltip's totals afresh (the stretch moved, sales were dropped, the setting changed).
---@param reason string
function Query.RebuildStats(reason)
    if statsJob then
        statsStale = true
        return
    end
    local startedMs = GetGameTimeMilliseconds()
    local now = Now()
    local windows = QueryUtils.Windows(tonumber(GSL.state.savedVars.tooltipDays) or 7, tonumber(GSL.state.savedVars.keepDays) or 30)
    local since = now - windows[1] * 86400
    local totals = QueryUtils.NewTotals()
    -- The wider stretches are read into the lists they have (QueryUtils.NewWide); until the
    -- reading ends the tooltip shows its first row alone.
    local reading, wideDays = wide, {}
    wideReady = false
    for index = 2, #windows do
        reading[index - 1] = QueryUtils.NewWide(reading[index - 1], windows[index], now - windows[index] * 86400, #Store.Items())
        wideDays[#wideDays + 1] = tostring(windows[index])
    end
    for index = #reading, #windows, -1 do
        reading[index] = nil
    end
    local cursor = QueryUtils.NewCursor(Store.GuildIds(), 0)
    local counted, frames = 0, 0
    statsStale = false
    statsJob = Query.Enqueue({
        label = "tooltip totals",
        Step = function(_job, deadlineMs)
            frames = frames + 1
            return WalkBlocks(cursor, deadlineMs, function(_guildId, block)
                counted = counted + QueryUtils.AddStatsBlock(totals, reading, block, since)
            end)
        end,
        Done = function(_job, dropped)
            statsJob = nil
            if not dropped then
                stats, statsSince, statsBuiltAt = totals, since, now
                wideReady = reading == wide
                -- Read again only because an hour passed, or because a sale came in while the
                -- reading before ran, the averages are the same but for that: what was worked
                -- out from them stands (a new revision has the Market's index built anew, 6 MB).
                if reason ~= HOUR_OLD and reason ~= CHANGED_WHILE_READING then
                    revision = revision + 1
                end
                GSL.Log("tooltip totals read (%s): %d sale(s) in %d day(s)%s, %d block(s), %d frame(s), %d ms; %d item id(s) held in several forms; %s", reason, counted, windows[1],
                    #wideDays > 0 and (", wider stretches of " .. table.concat(wideDays, " and ") .. " days") or "", cursor.read, frames,
                    GetGameTimeMilliseconds() - startedMs, Store.IdsInSeveralForms(), GSL.MemText())
            else
                -- The reading failed: the totals count as old, so the next look for old ones reads again
                -- (not at once, which would fail the same way frame after frame).
                statsBuiltAt = 0
            end
            if statsStale then
                Query.RebuildStats(CHANGED_WHILE_READING)
            end
        end,
    })
end

---A sale was just added to the ledger: count it in the tooltip's totals.
---@param item integer
---@param quantity integer
---@param price integer
---@param time integer
function Query.OnSaleAdded(item, quantity, price, time)
    -- The averages move by one sale in thousands: what was worked out from them stands (a sale
    -- comes in every few minutes, and the deals were read anew, ten seconds and more, at every
    -- opening: the user's logs, 2026-12-05). Query.SalesAdded says that some have come.
    salesAdded = salesAdded + 1
    if statsJob then
        statsStale = true
    elseif stats then
        QueryUtils.AddSale(stats, item, quantity, price, time, statsSince)
        if quantity > 0 and wideReady then
            QueryUtils.AddWide(wide, item, quantity, price, time)
        end
    end
end

---Read the tooltip's totals again where they are missing or old.
---@param reason string|nil what the log names a first reading by
function Query.RefreshStatsIfOld(reason)
    if not statsJob and (not stats or Now() - statsBuiltAt > STATS_MAX_AGE_S) then
        Query.RebuildStats(stats and HOUR_OLD or reason or "first reading")
    end
end

-- ---------------------------------------------------------------- the screen's lists

---Totals per item over a stretch.
---@param spec table { since: integer, guildId: integer|nil, allowed: table<integer, boolean>|nil }
---@param onProgress fun(fraction: number)|nil
---@param onDone fun(totals: GuildSalesLedgerTotals)
---@return GuildSalesLedgerJob
function Query.Items(spec, onProgress, onDone)
    local guildIds = spec.guildId and { spec.guildId } or Store.GuildIds()
    local totalBlocks = TotalBlocks(guildIds)
    local totals = QueryUtils.NewTotals()
    local cursor = QueryUtils.NewCursor(guildIds, spec.since)
    return Query.Enqueue({
        label = "items",
        Step = function(_job, deadlineMs)
            local finished = WalkBlocks(cursor, deadlineMs, function(_guildId, block)
                QueryUtils.AddBlock(totals, block, spec.since, spec.allowed)
            end)
            if onProgress and not finished then
                onProgress(Fraction(cursor, totalBlocks))
            end
            return finished
        end,
        Done = function(_job, dropped)
            if not dropped then
                onDone(totals)
            end
        end,
    })
end

---The best single sales by an order.
---@param spec table { since: integer, guildId: integer|nil, item: integer|nil, allowed: table|nil, sort: string, limit: integer }
---@param onProgress fun(fraction: number)|nil
---@param onDone fun(rows: GuildSalesLedgerSale[], top: table)
---@return GuildSalesLedgerJob
function Query.Sales(spec, onProgress, onDone)
    local guildIds = spec.guildId and { spec.guildId } or Store.GuildIds()
    local totalBlocks = TotalBlocks(guildIds)
    local top = QueryUtils.NewTop(spec.limit)
    local rankOf = QueryUtils.SaleRank(spec.sort)
    local cursor = QueryUtils.NewCursor(guildIds, spec.since)
    return Query.Enqueue({
        label = "sales",
        Step = function(_job, deadlineMs)
            local finished = WalkBlocks(cursor, deadlineMs, function(guildId, block)
                QueryUtils.AddSalesBlock(top, block, guildId, spec.since, rankOf, spec.item, spec.allowed)
            end)
            if onProgress and not finished then
                onProgress(Fraction(cursor, totalBlocks))
            end
            return finished
        end,
        Done = function(_job, dropped)
            if not dropped then
                onDone(QueryUtils.SettleTop(top), top)
            end
        end,
    })
end

-- ---------------------------------------------------------------- upkeep

---Drop the sales older than the Keep setting.
local function EnqueuePrune()
    Query.Enqueue({
        label = "drop old sales",
        Step = function()
            local keepDays = tonumber(GSL.state.savedVars.keepDays) or 30
            local dropped = Store.Prune(Now() - keepDays * 86400)
            if dropped > 0 then
                GSL.Log("dropped %d sale(s) older than %d day(s)", dropped, keepDays)
            end
            -- The listings that went are kept as long as sales are.
            local gone = GSL.Gone.Prune(Now() - keepDays * 86400)
            if gone > 0 then
                GSL.Log("dropped %d gone listing(s) older than %d day(s)", gone, keepDays)
            end
            return true
        end,
    })
end

---Renumber the item list once many of its items have no sale left: mark the items in use,
---write every block again with the new positions, then swap list and blocks in one step.
local function EnqueueRenumber()
    local generation, cursor, used, remap, newItems, newBlocks
    local phase = "mark"
    Query.Enqueue({
        label = "renumber items",
        Step = function(_job, deadlineMs)
            if phase == "mark" then
                if not cursor then
                    generation, cursor, used = Store.Generation(), QueryUtils.NewCursor(Store.GuildIds(), 0), {}
                end
                local finished = WalkBlocks(cursor, deadlineMs, function(_guildId, block)
                    for item in string.gmatch(block, "(%d+),[^;]*;") do
                        used[tonumber(item)] = true
                    end
                end)
                if not finished then
                    return false
                end
                local items = Store.Items()
                local kept = 0
                for position = 1, #items do
                    if used[position] then
                        kept = kept + 1
                    end
                end
                local unused = #items - kept
                if unused < RENUMBER_MIN_UNUSED or unused < RENUMBER_MIN_SHARE * #items then
                    return true
                end
                remap, newItems, newBlocks = {}, {}, {}
                for position = 1, #items do
                    if used[position] then
                        newItems[#newItems + 1] = items[position]
                        remap[position] = #newItems
                    end
                end
                for _, guildId in ipairs(Store.GuildIds()) do
                    newBlocks[guildId] = {}
                end
                cursor = QueryUtils.NewCursor(Store.GuildIds(), 0)
                phase = "write"
                GSL.Log("renumbering: %d of %d item(s) have no sale left", unused, #items)
                return false
            end
            local finished = WalkBlocks(cursor, deadlineMs, function(guildId, block, blockIndex)
                newBlocks[guildId][blockIndex] = StoreUtils.RemapBlock(block, remap)
            end)
            if not finished then
                return false
            end
            local screenOpen = GSL.Browse and GSL.Browse.IsShowing()
            if not screenOpen and Store.Replace(newItems, newBlocks, generation) then
                stats, wideReady = nil, false
                GSL.Log("renumbered: %d item(s) kept; %s", #newItems, GSL.MemText())
                Query.RebuildStats("renumbered")
            else
                GSL.Log("renumbering put off: %s", screenOpen and "the ledger screen is open" or "sales arrived meanwhile")
            end
            return true
        end,
    })
end

---Once per UI load, and whenever the Keep setting shrinks: drop old sales, renumber if worth it.
function Query.Upkeep()
    EnqueuePrune()
    EnqueueRenumber()
end

GSL.Query = Query
