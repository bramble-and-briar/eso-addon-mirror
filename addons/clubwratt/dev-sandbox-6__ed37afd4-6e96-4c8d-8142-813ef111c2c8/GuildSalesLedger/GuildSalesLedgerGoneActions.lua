-- GuildSalesLedgerGoneActions.lua: the listings that went, kept per trader.
--
-- ScanActions hands over two scans of one store when the later one is whole (Gone.Compare) and
-- every listing the player buys (Gone.Bought); GoneUtils says what a record is. Kept in this
-- megaserver's ledger as world.gone = { v, traders = { [guildId] = record } }, a record being
-- { name, blocks, bn, bo, n, cmp } (GoneUtils.NewRecord).
--
-- A store of the player's own guilds is compared like any other: its sales are in the ledger
-- exactly, from the game's history, so what was inferred of it can be held against what is
-- known. A reader that adds the two up leaves the inferred ones of those guilds out.
--
-- Kept as long as sales are (the Keep setting) and within GoneUtils.MAX_BYTES, the oldest going
-- first.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local Store = GSL.Store
local GoneUtils = GSL.GoneUtils

local Gone = {}

---@return table<integer, table> this megaserver's records, by the trader's guild id
local function Traders()
    return Store.Gone().traders
end

---@param guildId integer
---@param name string|nil the guild's name
---@return table the trader's record, made where there is none
local function RecordOf(guildId, name)
    local traders = Traders()
    local record = traders[guildId]
    if not GoneUtils.Valid(record) then
        record = GoneUtils.NewRecord(name)
        traders[guildId] = record
    end
    if name and name ~= "" then
        record.name = name
    end
    return record
end

---A whole scan of a store has taken the place of an earlier one: keep what it no longer holds.
---@param guildId integer
---@param old GuildSalesLedgerTrader the earlier scan
---@param new GuildSalesLedgerTrader the scan just ended
---@return table|nil comparison GoneUtils.Compare's result; nil where the two could not be compared
function Gone.Compare(guildId, old, new)
    local startedMs = GetGameTimeMilliseconds()
    local result = GoneUtils.Compare(old, new)
    if not result then
        GSL.Log("gone %s (%d): not compared (the scan before it is no earlier, or this one is not whole)", tostring(new.name), guildId)
        return nil
    end
    local record = RecordOf(guildId, new.name)
    StoreUtils.Pack(record.blocks, record.bn, record.bo, result.records, result.times)
    record.n = (record.n or 0) + #result.records
    record.cmp[#record.cmp + 1] = GoneUtils.ComparisonText(result)
    while #record.cmp > GoneUtils.MAX_COMPARISONS do
        table.remove(record.cmp, 1)
    end
    local dropped = Gone.Fit()
    GSL.Count("goneComparisons")
    -- The first comparisons on a console say whether a listing's end reads the same twice (apart, the widest) and what the records take.
    local events, bytes = Gone.Totals()
    GSL.Log("gone %s (%d): %d h after the scan before, of %d listing(s) %d stayed, %d went with time left, %d ran out, %d new; flags %d; ends agree to %d s, %d alike but for the end%s; %d ms; kept %d record(s), about %.2f of %d MB%s; %s",
        tostring(record.name), guildId, result.windowHours, result.before, result.stayed, result.went, result.lapsed, result.new, result.flags, result.drift, result.apart,
        result.timesOff and " (the ends are not gone by: matched without them)" or "", GetGameTimeMilliseconds() - startedMs, events, bytes / (1024 * 1024),
        GoneUtils.MAX_BYTES / (1024 * 1024), dropped > 0 and GSL.Fmt(", %d of the oldest dropped to fit", dropped) or "", GSL.MemText())
    return result
end

---The player bought a listing: the one going whose cause is known.
---@param guildId integer the trader's guild
---@param name string|nil the guild's name
---@param key string the item's key as the link gives it
---@param stack integer
---@param price integer
---@param leftSeconds number|nil what the listing still had to run
function Gone.Bought(guildId, name, key, stack, price, leftSeconds)
    local now = GetTimeStamp()
    local record = RecordOf(guildId, name)
    StoreUtils.Pack(record.blocks, record.bn, record.bo, { GoneUtils.Encode(key, stack, price, now, GoneUtils.KIND_BOUGHT, 0, math.max(0, math.floor((leftSeconds or 0) / 3600))) }, { now })
    record.n = (record.n or 0) + 1
end

---A search at a trader did not find a listing the scan kept of it holds and the search should
---have returned (SearchActions): it was bought or taken down since the scan.
---@param guildId integer the trader's guild
---@param name string|nil the guild's name
---@param key string the item's key
---@param stack integer
---@param price integer
---@param leftSeconds number what the listing still had to run
---@param windowSeconds number since the scan that held it: it went somewhere in that time
---@param cheaperStayed boolean a cheaper listing of the item is among the results
---@param reposted boolean its seller has the item among the results in a listing that is new
function Gone.Went(guildId, name, key, stack, price, leftSeconds, windowSeconds, cheaperStayed, reposted)
    local now = GetTimeStamp()
    local record = RecordOf(guildId, name)
    local BY_SEARCH = true
    StoreUtils.Pack(record.blocks, record.bn, record.bo, { GoneUtils.Encode(key, stack, price, now, GoneUtils.Kind(cheaperStayed, reposted, BY_SEARCH),
        math.max(0, math.floor((windowSeconds or 0) / 3600)), math.max(0, math.floor((leftSeconds or 0) / 3600))) }, { now })
    record.n = (record.n or 0) + 1
end

---What was worked out from the listings kept as gone (the Market's index: its counts of them, how
---fast its items sell) is of what was kept before: whoever holds such is told. FinderActions
---loads after this file.
---@param why string
local function ToldChanged(why)
    if GSL.Finder and GSL.Finder.GoneChanged then
        GSL.Finder.GoneChanged(why)
    end
end

---Drop what is older than the cutoff.
---@param cutoff integer seconds since 1970
---@return integer records dropped
function Gone.Prune(cutoff)
    local dropped = 0
    for guildId, record in pairs(Traders()) do
        if not GoneUtils.Valid(record) then
            Traders()[guildId] = nil
        else
            for k = #record.blocks, 1, -1 do
                if (record.bn[k] or 0) < cutoff then
                    local count = StoreUtils.CountSales(record.blocks[k])
                    table.remove(record.blocks, k)
                    table.remove(record.bn, k)
                    table.remove(record.bo, k)
                    record.n = math.max(0, (record.n or 0) - count)
                    dropped = dropped + count
                end
            end
        end
    end
    if dropped > 0 then
        ToldChanged("old ones dropped")
    end
    return dropped
end

---Keep within GoneUtils.MAX_BYTES: the oldest blocks go, whichever trader's.
---@return integer records dropped
function Gone.Fit()
    local traders = Traders()
    local drop = GoneUtils.Overflow(traders, GoneUtils.MAX_BYTES)
    -- A trader's blocks from the last on, so the numbers of the ones still to go stand.
    table.sort(drop, function(a, b)
        if a.guildId ~= b.guildId then
            return a.guildId < b.guildId
        end
        return a.block > b.block
    end)
    local dropped = 0
    for _, entry in ipairs(drop) do
        local record = traders[entry.guildId]
        local count = StoreUtils.CountSales(record.blocks[entry.block])
        table.remove(record.blocks, entry.block)
        table.remove(record.bn, entry.block)
        table.remove(record.bo, entry.block)
        record.n = math.max(0, (record.n or 0) - count)
        dropped = dropped + count
    end
    if dropped > 0 then
        ToldChanged("made to fit")
    end
    return dropped
end

---@param guildId integer
---@return table|nil the trader's record
function Gone.Record(guildId)
    local record = Traders()[guildId]
    return GoneUtils.Valid(record) and record or nil
end

---@return integer[] the traders listings are kept as gone of
function Gone.GuildIds()
    local ids = {}
    for guildId, record in pairs(Traders()) do
        if GoneUtils.Valid(record) then
            ids[#ids + 1] = guildId
        end
    end
    table.sort(ids)
    return ids
end

---@param guildId integer
---@return table|nil the last comparison made of the trader's store (GoneUtils.ReadComparison)
function Gone.LastComparison(guildId)
    local record = Gone.Record(guildId)
    return record and GoneUtils.ReadComparison(record.cmp[#record.cmp]) or nil
end

---@return integer records kept
---@return integer bytes what they cost in memory, roughly
---@return integer comparisons kept
---@return integer traders with a record
function Gone.Totals()
    local records, bytes, comparisons, traders = 0, 0, 0, 0
    for _, record in pairs(Traders()) do
        if GoneUtils.Valid(record) then
            traders = traders + 1
            records = records + (record.n or 0)
            comparisons = comparisons + #record.cmp
            bytes = bytes + StoreUtils.BytesOf(record.blocks) + 32 * #record.blocks + StoreUtils.BytesOf(record.cmp)
        end
    end
    return records, bytes, comparisons, traders
end

---One line for the Status row; nil while nothing has been compared.
---@return string|nil
function Gone.StatusLine()
    local records, bytes, comparisons, traders = Gone.Totals()
    if records == 0 and comparisons == 0 then
        return nil
    end
    return string.format("Gone listings kept: %s from %d rescan(s) of %d trader(s), about %.1f of %d MB.", GSL.QueryUtils.Number(records), comparisons, traders, bytes / (1024 * 1024),
        GoneUtils.MAX_BYTES / (1024 * 1024))
end

---Forget every record of this megaserver.
function Gone.Forget()
    local traders = Traders()
    for guildId in pairs(traders) do
        traders[guildId] = nil
    end
    ToldChanged("forgotten")
end

GSL.Gone = Gone
