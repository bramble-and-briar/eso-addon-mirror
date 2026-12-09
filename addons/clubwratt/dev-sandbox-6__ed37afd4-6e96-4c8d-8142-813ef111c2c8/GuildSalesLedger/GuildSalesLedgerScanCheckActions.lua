-- GuildSalesLedgerScanCheckActions.lua: the scans kept checked once a UI load and as the Scans tab opens; a scan whose
-- figures do not agree with each other is written to the log whole (ScanCheckUtils). Nothing is changed.
--
-- James, 2026-12-08 about 18:10, of Harbingers of Light on the Scans tab (145 items, 32 sellers, zero listings, about
-- 0 MB, 4,000 sold a day): "I'm going to hold off on scanning it so that you can potentially add some debug logs and
-- figure out what the data looks like and how it got into that state". In steps on the add-on's queue (Query.Enqueue),
-- never in the load's frame nor the Scans' own: a scan's check reads its parts' lengths and no listing, so a step of
-- the queue's frame share takes many scans.
local GSL = GuildSalesLedger
local ScanCheckUtils = GSL.ScanCheckUtils

local ScanCheck = {}

local job = nil     -- the check on the queue, until it ends

---@param guildId integer
---@param record table
---@param now integer
---@return string[]|nil lines where it broke a rule; nil where it holds together
local function CheckOne(guildId, record, now)
    local Gone, ScanUtils = GSL.Gone, GSL.ScanUtils
    local facts = ScanCheckUtils.Facts(record)
    local traffic, est, busy, rank, of = Gone.Traffic(guildId)
    local demand = Gone.Demand()
    local ctx = { now = now, traffic = traffic, est = est, busy = busy, rank = rank, of = of,
        inputs = type(demand) == "table" and type(demand.traders) == "table" and demand.traders[guildId] or nil,
        comparison = Gone.LastComparison(guildId) }
    local broken = ScanCheckUtils.Broken(record, facts, ctx)
    if #broken == 0 then
        return nil
    end
    -- (What the add-on works out of it, as the Scans' MB does: under its own call, a record out of shape may not answer.)
    local okBytes, bytes = pcall(ScanUtils.Bytes, record)
    ctx.bytes = okBytes and bytes or ("not worked out: " .. tostring(bytes))
    return ScanCheckUtils.Lines(guildId, record, facts, ctx, broken)
end
ScanCheck.CheckOne = CheckOne

---One step: scans checked until the frame's share is used.
---@param one table the job
---@param deadlineMs integer
---@return boolean finished
local function Step(one, deadlineMs)
    local startedMs = GetGameTimeMilliseconds()
    one.steps = one.steps + 1
    if not one.ids then
        local ids = {}
        for guildId in pairs(GSL.Store.Traders()) do
            ids[#ids + 1] = guildId
        end
        table.sort(ids, function(a, b) return tostring(a) < tostring(b) end)
        one.ids, one.at = ids, 1
    end
    local traders, now = GSL.Store.Traders(), GetTimeStamp()
    while one.at <= #one.ids do
        local guildId = one.ids[one.at]
        one.at = one.at + 1
        local record = traders[guildId]
        if record ~= nil then
            one.checked = one.checked + 1
            local lines = nil
            if type(record) == "table" then
                lines = CheckOne(guildId, record, now)
            else
                lines = { GSL.Fmt("scan check: %s broke: the record is a %s, not a table", tostring(guildId), type(record)) }
            end
            if lines then
                one.broke = one.broke + 1
                for _, line in ipairs(lines) do
                    GSL.Log("%s", line)
                end
            end
        end
        if GetGameTimeMilliseconds() >= deadlineMs then
            break
        end
    end
    one.ms = one.ms + (GetGameTimeMilliseconds() - startedMs)
    if one.at > #one.ids then
        GSL.Log("%s", ScanCheckUtils.Header(one.why, one.checked, one.broke, one.ms, one.steps))
        return true
    end
    return false
end

-- It waits for the queue to stand idle (the Market's building, the index's putting right go first, their bar as it
-- was), looked at every WAIT_MS, and goes on the queue anyway after WAIT_MOST_MS.
local WAIT_MS, WAIT_MOST_MS = 500, 120000
local waiting = nil     -- { why, sinceMs } a check asked for, not yet on the queue

local function Enqueue()
    local why = waiting and waiting.why or "?"
    waiting = nil
    job = GSL.Query.Enqueue({ label = "scan check", quiet = true, why = why, steps = 0, checked = 0, broke = 0, ms = 0,
        Step = Step, Done = function() job = nil end })
end

local function Wait()
    if not waiting then
        return
    end
    if GSL.Query.Pending() == 0 or GetGameTimeMilliseconds() - waiting.sinceMs >= WAIT_MOST_MS then
        Enqueue()
        return
    end
    zo_callLater(GSL.Guard("ScanCheckWait", Wait), WAIT_MS)
end

---Check every scan kept, in steps on the queue once it stands idle; one check at a time (a second asked for while one
---waits or runs is that one).
---@param why string what set it off, for the log
---@return boolean asked
function ScanCheck.Run(why)
    if job or waiting then
        return false
    end
    waiting = { why = tostring(why), sinceMs = GetGameTimeMilliseconds() }
    zo_callLater(GSL.Guard("ScanCheckWait", Wait), WAIT_MS)
    return true
end

---@return boolean a check waits or is on the queue
function ScanCheck.Pending()
    return job ~= nil or waiting ~= nil
end

-- Once a UI load, as the world is first entered: the saved data is read by then (Store.Initialize, at the add-on's load).
if rawget(_G, "EVENT_PLAYER_ACTIVATED") and rawget(_G, "EVENT_MANAGER") then
    EVENT_MANAGER:RegisterForEvent(GSL.name .. "_ScanCheck", EVENT_PLAYER_ACTIVATED, GSL.Guard("ScanCheckLoad", function()
        EVENT_MANAGER:UnregisterForEvent(GSL.name .. "_ScanCheck", EVENT_PLAYER_ACTIVATED)
        -- (gsl-judge: the one-time repair of the broken comparison of 2026-12-08, before the check reads the scans.)
        GSL.Gone.RepairOnLoad()
        ScanCheck.Run("the UI load")
    end))
end

GSL.ScanCheck = ScanCheck

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("ScanCheckActions")
end
