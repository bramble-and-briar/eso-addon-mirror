-- GuildSalesLedgerScanUtils.lua: a guild trader's listings as a scan keeps them (pure).
--
-- A scan is one search at one trader, read from its first page to its last. It is kept in the
-- ledger's own text forms (StoreUtils), with an item list of its own:
--   an item     "id:subtype:level:instance;quality;name"
--   a listing   "item,stack,price,expiry[,seller];"  the item's position in the scan's item
--               list, the stack size, the gold asked for the stack, when the listing runs out
--               (seconds since StoreUtils.EPOCH) and the seller's position in the scan's seller
--               list. This is a sale's form, so whatever reads sales reads listings.
-- Listings are held as blocks of text under StoreUtils.BLOCK_LIMIT bytes, for a sale's reasons:
-- a table per listing costs ten times the memory, and the console fails to save a longer string.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local QueryUtils = GSL.QueryUtils

local ScanUtils = {}

-- A listing runs 30 days: a scan older than that holds nothing still for sale.
ScanUtils.MAX_AGE_S = 30 * 86400
-- Scans kept, one per trader: a large store's scan takes about a megabyte of the add-on memory.
ScanUtils.MAX_TRADERS = 5

local MAX_NAME_LENGTH = 60

---@param name string the guild's name
---@return GuildSalesLedgerTrader an empty scan
function ScanUtils.NewRecord(name)
    name = tostring(name or "")
    if #name > MAX_NAME_LENGTH then
        name = string.sub(name, 1, MAX_NAME_LENGTH)
    end
    return { name = name, at = 0, pages = 0, n = 0, done = false, items = {}, sellers = {}, blocks = {}, bn = {}, bo = {} }
end

---@param record any what the saved variables hold for a trader
---@return boolean it has a scan's shape
function ScanUtils.Valid(record)
    return type(record) == "table" and type(record.items) == "table" and type(record.sellers) == "table" and type(record.blocks) == "table"
        and type(record.bn) == "table" and type(record.bo) == "table" and type(record.n) == "number" and type(record.at) == "number"
end

---@param name any a seller's name as the game gives it
---@return string|nil the name as it is kept; nil where there is none
function ScanUtils.SellerText(name)
    if type(name) ~= "string" or name == "" then
        return nil
    end
    if #name > MAX_NAME_LENGTH then
        return string.sub(name, 1, MAX_NAME_LENGTH)
    end
    return name
end

---Whether a scan just ended takes the place of the one kept for its trader. A scan that ran to
---the last page always does; one stopped early does unless the scan kept holds more listings.
---@param new GuildSalesLedgerTrader
---@param old GuildSalesLedgerTrader|nil
---@return boolean
function ScanUtils.Keeps(new, old)
    if (new.n or 0) <= 0 then
        return false
    end
    if not old or new.done then
        return true
    end
    return new.n >= (old.n or 0)
end

---@param traders table<integer, GuildSalesLedgerTrader>
---@param now integer seconds since 1970
---@return integer[] the traders whose scan is too old to hold a listing still for sale, or is no scan
function ScanUtils.Outdated(traders, now)
    local ids = {}
    for guildId, record in pairs(traders) do
        if not ScanUtils.Valid(record) or now - record.at > ScanUtils.MAX_AGE_S then
            ids[#ids + 1] = guildId
        end
    end
    table.sort(ids)
    return ids
end

---@param traders table<integer, GuildSalesLedgerTrader>
---@param keepId integer the trader just scanned, never dropped
---@param max integer scans to keep
---@return integer[] the traders to drop, the oldest scan first
function ScanUtils.Overflow(traders, keepId, max)
    local ids = {}
    for guildId in pairs(traders) do
        if guildId ~= keepId then
            ids[#ids + 1] = guildId
        end
    end
    table.sort(ids, function(a, b)
        local atA, atB = traders[a].at or 0, traders[b].at or 0
        if atA ~= atB then
            return atA < atB
        end
        return a < b
    end)
    local drop = {}
    for index = 1, #ids + 1 - max do
        drop[#drop + 1] = ids[index]
    end
    return drop
end

---@param record GuildSalesLedgerTrader
---@param guildId integer
---@return string the name to call the trader's guild by
function ScanUtils.Name(record, guildId)
    if record.name and record.name ~= "" then
        return record.name
    end
    return "Guild " .. tostring(guildId)
end

---@param record GuildSalesLedgerTrader
---@return string "12,340 listing(s) on 124 page(s)"
function ScanUtils.Size(record)
    return string.format("%s listing(s) on %s page(s)", QueryUtils.Number(record.n or 0), QueryUtils.Number(record.pages or 0))
end

---One line about a scan kept, for the Status row.
---@param record GuildSalesLedgerTrader
---@param now integer
---@return string "12,340 listing(s) on 124 page(s), 3 h ago" and ", stopped early" where it did not reach the last page
function ScanUtils.Summary(record, now)
    return string.format("%s, %s%s", ScanUtils.Size(record), QueryUtils.Ago(now - (record.at or now)), record.done and "" or ", stopped early")
end

---What a scan's end tells the player after the outcome: what is kept.
---@param new GuildSalesLedgerTrader the scan just ended
---@param old GuildSalesLedgerTrader|nil the scan kept for the trader until now
---@param kept boolean ScanUtils.Keeps' answer
---@param now integer
---@return string
function ScanUtils.KeptText(new, old, kept, now)
    if (new.n or 0) <= 0 then
        return "nothing was read"
    end
    if kept then
        return ScanUtils.Size(new) .. " kept"
    end
    return string.format("%s read; the scan of %s with %s is kept", ScanUtils.Size(new), QueryUtils.Ago(now - (old.at or now)), ScanUtils.Size(old))
end

---What a scan costs in Lua memory, roughly.
---@param record GuildSalesLedgerTrader
---@return integer bytes
function ScanUtils.Bytes(record)
    return StoreUtils.BytesOf(record.items) + StoreUtils.BytesOf(record.sellers) + StoreUtils.BytesOf(record.blocks) + 32 * #record.blocks
end

---What the results list says while a page is awaited.
---@param name string the guild's name
---@param record GuildSalesLedgerTrader the scan so far
---@return string
function ScanUtils.ProgressText(name, record)
    return string.format("Scanning %s: %s read. Back stops it and keeps them.", name, ScanUtils.Size(record))
end

GSL.ScanUtils = ScanUtils
