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
local BLOCKS_PER_FRAME = 25          -- about 2,000 sales, whatever the clock says
local STATS_MAX_AGE_S = 3600         -- the tooltip's stretch moves with the clock: read again after this
local RENUMBER_MIN_UNUSED = 500      -- items without a sale left before a renumbering is worth it
local RENUMBER_MIN_SHARE = 0.3

---@type GuildSalesLedgerJob[]
local queue = {}
local ticking = false

---@type GuildSalesLedgerTotals|nil
local stats = nil       -- totals over the tooltip's stretch
local statsSince = 0
local statsBuiltAt = 0
local statsJob = nil
local statsStale = false -- a sale arrived, or the setting changed, while the totals were being read

local function Now()
    return GetTimeStamp()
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
        local ok, result = GSL.SafeCall("Job " .. tostring(job.label), job.Step, job, GetGameTimeMilliseconds() + FRAME_BUDGET_MS)
        finished, failed = (not ok) or result == true, not ok
    end
    if finished then
        table.remove(queue, 1)
        if job.Done then
            GSL.SafeCall("JobDone " .. tostring(job.label), job.Done, job, failed or job.cancelled == true)
        end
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

---The guilds' average for one over the tooltip's stretch, and the sales behind it.
---@param itemLink string
---@return number|nil average nil where the guilds sold none in the stretch
---@return integer sales
function Query.GuildAverage(itemLink)
    if not stats then
        return nil, 0
    end
    local key, itemId = Item.KeyOfLink(itemLink)
    local item = key and Store.FindItem(key, itemId)
    local sales = item and stats.count[item] or 0
    if sales <= 0 then
        return nil, 0
    end
    return QueryUtils.Average(stats, item), sales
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
    local since = now - (tonumber(GSL.state.savedVars.tooltipDays) or 7) * 86400
    local totals = QueryUtils.NewTotals()
    local cursor = QueryUtils.NewCursor(Store.GuildIds(), 0)
    local counted, frames = 0, 0
    statsStale = false
    statsJob = Query.Enqueue({
        label = "tooltip totals",
        Step = function(_job, deadlineMs)
            frames = frames + 1
            return WalkBlocks(cursor, deadlineMs, function(_guildId, block)
                counted = counted + QueryUtils.AddBlock(totals, block, since)
            end)
        end,
        Done = function(_job, dropped)
            statsJob = nil
            if not dropped then
                stats, statsSince, statsBuiltAt = totals, since, now
                GSL.Log("tooltip totals read (%s): %d sale(s) in %d day(s), %d block(s), %d frame(s), %d ms; %s", reason, counted,
                    tonumber(GSL.state.savedVars.tooltipDays) or 7, cursor.read, frames, GetGameTimeMilliseconds() - startedMs, GSL.MemText())
            end
            if statsStale then
                Query.RebuildStats("changed while reading")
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
    if statsJob then
        statsStale = true
    elseif stats then
        QueryUtils.AddSale(stats, item, quantity, price, time, statsSince)
    end
end

---Read the tooltip's totals again where they are missing or old.
function Query.RefreshStatsIfOld()
    if not statsJob and (not stats or Now() - statsBuiltAt > STATS_MAX_AGE_S) then
        Query.RebuildStats(stats and "an hour old" or "first reading")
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
                stats = nil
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
