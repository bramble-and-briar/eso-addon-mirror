-- GuildSalesLedgerScanCheckUtils.lua: the figures of a trader scan kept, checked against each other (pure).
--
-- James, 2026-12-08 about 18:10, of the Scans tab: Harbingers of Light read as a full scan of 145 items and 32 sellers,
-- zero listings, about 0 MB, and 4,000 sold a day ("It's definitely some sort of corrupt scan that happened ... I'm going
-- to hold off on scanning it so that you can potentially add some debug logs and figure out what the data looks like").
-- The rules below are the figures a scan kept can only hold together; a record that breaks one is written out whole
-- (ScanCheckActions: its saved fields, its parts, what the add-on computes of it, its last comparison and its traffic),
-- so the export shows what the saved data is. Nothing here changes a record.
local GSL = GuildSalesLedger

local ScanCheckUtils = {}

-- The traffic figure above which a trader's Sold/Day cannot be true. The honest figures in James's log, 2026-12-08:
-- Aldmeri Nation 742.9 a day (console.log L28405), Harbingers of Dismay 615.9 (L28127), RNGezus 540.9 (L28458),
-- Harbingers of Light itself 450.6 (L27984); the busiest of his traders reads under 750. 2,000 is over two and a half
-- times the busiest honest one and half the figure that cannot be true.
ScanCheckUtils.TRAFFIC_BOUND = 2000
-- (No rule judges a comparison's figures: the record's second line prints its last comparison as it is. James,
-- 2026-12-08, of a rule that doubted one calling most of a store gone: "That comparison rule makes no sense to me. I
-- think we just want to fix the underlying problem so it doesn't happen again".)

local PACKED_SIZE = 15      -- bytes a listing takes in the packed form (StoreUtils.EncodeListing)

-- The fields a scan kept is saved with, by the type each is to have (GuildSalesLedgerTypes' GuildSalesLedgerTrader;
-- `topAt` from the top-up, 0.54.1). One of another type, or a field not named here, breaks the rule of types.
ScanCheckUtils.TYPES = {
    v = "number", name = "string", at = "number", t0 = "number", pages = "number", n = "number", done = "boolean",
    ni = "number", ns = "number", ended = "number", by = "number", seams = "number", topAt = "number", where = "string",
    order = "string", since = "number", fresh = "number", seen = "boolean",
    sellers = "table", blocks = "table", bn = "table", bo = "table", items = "table", base = "table", foundAt = "table", foundLo = "table",
}
-- The fields every scan kept holds (ScanUtils.Valid's, and `name`, `pages`, `done`).
ScanCheckUtils.REQUIRED = { "name", "at", "pages", "n", "done", "sellers", "blocks", "bn", "bo" }
-- Fields that hold a time (seconds since 1970): written with their hours ago as well.
ScanCheckUtils.TIMES = { at = true, t0 = true, topAt = true, since = true }

---A strict order of a table's keys: by type, then by their text.
local function KeyOrder(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then
        return ta < tb
    end
    return tostring(a) < tostring(b)
end

---@param list any a table of strings, as saved (a broken one may hold anything)
---@return integer entries
---@return integer bytes the total length of its strings
---@return integer others entries that are not strings
local function Strings(list)
    local count, bytes, others = 0, 0, 0
    if type(list) ~= "table" then
        return 0, 0, 0
    end
    for _, value in pairs(list) do
        count = count + 1
        if type(value) == "string" then
            bytes = bytes + #value
        else
            others = others + 1
        end
    end
    return count, bytes, others
end
ScanCheckUtils.Strings = Strings

---What a record's parts hold, read off their lengths alone (no listing is read).
---@param record table a scan kept, as saved
---@return table { packed, items, itemBytes, sellerStrings, sellerBytes, sellerOthers, blocks, blockBytes, blockOthers, byLength, bn, bo, readCount }
function ScanCheckUtils.Facts(record)
    local facts = { packed = record.v == 2 }
    facts.items, facts.itemBytes = Strings(record.items)
    facts.sellerStrings, facts.sellerBytes, facts.sellerOthers = Strings(record.sellers)
    facts.blocks, facts.blockBytes, facts.blockOthers = Strings(record.blocks)
    facts.bn = Strings(record.bn)
    facts.bo = Strings(record.bo)
    -- In the packed form each listing is 15 bytes: their number by the blocks' length. (Today's form: not read off.)
    facts.byLength = facts.packed and math.floor(facts.blockBytes / PACKED_SIZE) or nil
    facts.readCount = (type(record.n) == "number" and record.n or 0) + (type(record.ended) == "number" and record.ended or 0)
    facts.itemCount = facts.packed and (type(record.ni) == "number" and record.ni or 0) or facts.items
    facts.sellerCount = facts.packed and (type(record.ns) == "number" and record.ns or 0) or facts.sellerStrings
    return facts
end

---The rules a scan kept breaks.
---@param record table a scan kept, as saved
---@param facts table ScanCheckUtils.Facts'
---@param ctx table { traffic: number|nil (Sold/Day), comparison: table|nil (GoneUtils.ReadComparison's), now: integer }
---@return string[] the rules broken, in words; empty where it holds together
function ScanCheckUtils.Broken(record, facts, ctx)
    local broken = {}
    local n = record.n
    if (type(n) ~= "number" or n + (type(record.ended) == "number" and record.ended or 0) <= 0) and (facts.itemCount > 0 or facts.sellerCount > 0) then
        broken[#broken + 1] = "no listings, yet items or sellers"
    end
    if facts.itemCount > facts.readCount then
        broken[#broken + 1] = "items over listings"
    end
    if facts.packed and type(n) == "number" then
        local need = n * PACKED_SIZE
        if facts.blockBytes < need then
            broken[#broken + 1] = string.format("size short: %d listing(s) need %d byte(s), the blocks hold %d", n, need, facts.blockBytes)
        elseif type(record.by) == "number" and record.by < facts.blockBytes then
            broken[#broken + 1] = string.format("size short: its saved size %d under its blocks' %d byte(s)", record.by, facts.blockBytes)
        end
    end
    if type(ctx.traffic) == "number" and ctx.traffic > ScanCheckUtils.TRAFFIC_BOUND then
        broken[#broken + 1] = string.format("traffic over %d a day", ScanCheckUtils.TRAFFIC_BOUND)
    end
    if type(record.topAt) == "number" and type(record.at) == "number" and record.topAt < record.at then
        broken[#broken + 1] = "top-up before its scan's own time"
    end
    local keys = {}
    for key in pairs(record) do
        keys[#keys + 1] = key
    end
    table.sort(keys, KeyOrder)
    for _, key in ipairs(keys) do
        local want, got = ScanCheckUtils.TYPES[key], type(record[key])
        if not want then
            broken[#broken + 1] = string.format("field %s not known (%s)", tostring(key), got)
        elseif got ~= want then
            broken[#broken + 1] = string.format("field %s is a %s, not a %s", tostring(key), got, want)
        end
    end
    for _, key in ipairs(ScanCheckUtils.REQUIRED) do
        if record[key] == nil then
            broken[#broken + 1] = string.format("field %s missing", key)
        end
    end
    if facts.sellerOthers > 0 or facts.blockOthers > 0 then
        broken[#broken + 1] = string.format("parts not text: %d seller part(s), %d block(s)", facts.sellerOthers, facts.blockOthers)
    end
    return broken
end

---@param value any
---@param now integer
---@param key any
---@return string
local function Scalar(key, value, now)
    if type(value) == "number" and ScanCheckUtils.TIMES[key] then
        return string.format("%s=%s (%s)", tostring(key), tostring(value), GSL.QueryUtils.Ago(now - value))
    elseif type(value) == "string" then
        return string.format("%s=%q", tostring(key), value)
    end
    return string.format("%s=%s", tostring(key), tostring(value))
end

---Every scalar field of a table by its saved name, then its tables with their entries counted.
---@param record table
---@param now integer
---@return string scalars
---@return string tables
function ScanCheckUtils.Fields(record, now)
    local keys = {}
    for key in pairs(record) do
        keys[#keys + 1] = key
    end
    table.sort(keys, KeyOrder)
    local scalars, tables = {}, {}
    for _, key in ipairs(keys) do
        local value = record[key]
        if type(value) == "table" then
            tables[#tables + 1] = string.format("%s[%d]", tostring(key), (Strings(value)))
        else
            scalars[#scalars + 1] = Scalar(key, value, now)
        end
    end
    return table.concat(scalars, " "), table.concat(tables, " ")
end

---@param c table|nil GoneUtils.ReadComparison's
---@param now integer
---@return string
function ScanCheckUtils.ComparisonText(c, now)
    if type(c) ~= "table" then
        return "none kept"
    end
    return string.format("at %s (%s), window %s, before %s, stayed %s, went %s, ran out %s, new %s, flags %s, likely %s",
        tostring(c.at), type(c.at) == "number" and GSL.QueryUtils.Ago(now - c.at) or "-", type(c.windowHours) == "number" and GSL.QueryUtils.Span(c.windowHours * 3600) or "-", tostring(c.before), tostring(c.stayed),
        tostring(c.went), tostring(c.lapsed), tostring(c.new), tostring(c.flags), tostring(c.likely))
end

---@param one table|nil GoneUtils.Demand's figures of the trader (its traffic and what it was worked from)
---@return string
local function Inputs(one)
    if type(one) ~= "table" then
        return "no figures"
    end
    local keys, parts = {}, {}
    for key in pairs(one) do
        keys[#keys + 1] = key
    end
    table.sort(keys, KeyOrder)
    for _, key in ipairs(keys) do
        local value = one[key]
        if type(value) == "number" then
            parts[#parts + 1] = string.format("%s=%.4g", tostring(key), value)
        elseif type(value) ~= "table" and type(value) ~= "function" then
            parts[#parts + 1] = string.format("%s=%s", tostring(key), tostring(value))
        end
    end
    return table.concat(parts, " ")
end

---The two lines of a scan kept that broke a rule.
---@param guildId integer
---@param record table
---@param facts table ScanCheckUtils.Facts'
---@param ctx table { now, traffic, est, busy, rank, of, inputs (GoneUtils.Demand's of the trader), comparison, bytes (ScanUtils.Bytes), stopped (a scan stopped early of this trader in this UI load: { pages, n } or nil) }
---@param broken string[] ScanCheckUtils.Broken's
---@return string[] two lines
function ScanCheckUtils.Lines(guildId, record, facts, ctx, broken)
    local now = ctx.now
    local name = type(record.name) == "string" and record.name ~= "" and record.name or ("Guild " .. tostring(guildId))
    local scalars, tables = ScanCheckUtils.Fields(record, now)
    local base = record.base
    local baseText = "none"
    if type(base) == "table" then
        local baseScalars = ScanCheckUtils.Fields(base, now)
        baseText = baseScalars
    end
    local first = string.format("scan check: %s (%s) broke: %s | saved: %s | tables: %s", name, tostring(guildId), table.concat(broken, "; "), scalars, tables)
    local second = string.format("scan check: %s (%s): parts: items %d (%s), sellers %d string(s) %d byte(s), listings %d block(s) %d byte(s)%s, bn %d bo %d; pages %s, done %s, stopped early %s, top-up %s; computes: ItemCount %d, SellerCount %d, listings %d (n %s + ended %s), Bytes %s; base: %s; last comparison: %s; traffic %s a day (est %s, busy %s, rank %s of %s) from %s",
        name, tostring(guildId), facts.itemCount, facts.packed and "the one item list" or GSL.Fmt("own list, %d byte(s)", facts.itemBytes),
        facts.sellerStrings, facts.sellerBytes, facts.blocks, facts.blockBytes, facts.byLength and GSL.Fmt(" = %d listing(s) by length", facts.byLength) or "",
        facts.bn, facts.bo, tostring(record.pages), tostring(record.done), record.done == false and "yes" or "no",
        type(record.topAt) == "number" and GSL.Fmt("%d (%s)", record.topAt, GSL.QueryUtils.Ago(now - record.topAt)) or "none",
        facts.itemCount, facts.sellerCount, facts.readCount, tostring(record.n), tostring(record.ended), tostring(ctx.bytes),
        baseText, ScanCheckUtils.ComparisonText(ctx.comparison, now),
        type(ctx.traffic) == "number" and string.format("%.1f", ctx.traffic) or "none", tostring(ctx.est), tostring(ctx.busy), tostring(ctx.rank), tostring(ctx.of),
        Inputs(ctx.inputs))
    return { first, second }
end

---@param why string what set the check off
---@param checked integer scans kept checked
---@param brokeCount integer of them, those that broke a rule
---@param ms integer the add-on's own time in the check's steps
---@param steps integer
---@return string
function ScanCheckUtils.Header(why, checked, brokeCount, ms, steps)
    return string.format("scan check (%s): %d of %d kept scan(s) broke a rule; %d ms in %d step(s); nothing changed", why, brokeCount, checked, ms, steps)
end

GSL.ScanCheckUtils = ScanCheckUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("ScanCheckUtils")
end
