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
-- Scans kept, one per trader, of as many traders as fit MAX_BYTES of add-on memory: a round of
-- the cities' traders is some 36 stores, a full one (15,000 listings) about 1.2 MB and most of
-- them far from full. 16 MB is the user's call (2026-12-05: his pool stands at 65 MB of the 90
-- where the game switches the add-ons off, and he would rather hold a round than be held to
-- 3 MB): about a third of 36 full stores, what is kept being loaded at every UI load. The
-- oldest scan goes first; the stores of the player's own guilds are the ones he asked to
-- search, so one of his own goes only when no other trader's is left to go. The two counts are
-- bounds no round is expected to reach.
ScanUtils.MAX_BYTES = 16 * 1024 * 1024
ScanUtils.MAX_SCANS = 60
ScanUtils.MAX_OTHERS = 60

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

local MAX_WHERE_LENGTH = 60

---Where a store was scanned, from what the game calls the place and its zone.
---@param place string|nil the place the player stands in ("Mournhold")
---@param zone string|nil its zone ("Deshaan")
---@return string|nil "Mournhold, Deshaan"; the one name where there is one or both are the same; nil where there is none
function ScanUtils.Where(place, zone)
    -- A name can carry the game's grammar marks after a caret ("Mournhold^N,in").
    local function Clean(text)
        text = string.gsub(tostring(text or ""), "%^.*$", "")
        return (string.gsub(text, "^%s*(.-)%s*$", "%1"))
    end
    place, zone = Clean(place), Clean(zone)
    local text = place
    if place == "" then
        text = zone
    elseif zone ~= "" and zone ~= place then
        text = place .. ", " .. zone
    end
    if text == "" then
        return nil
    end
    return string.sub(text, 1, MAX_WHERE_LENGTH)
end

---@param where string|nil ScanUtils.Where's
---@return string|nil the place alone ("Mournhold"), for where there is little room
function ScanUtils.Place(where)
    if type(where) ~= "string" or where == "" then
        return nil
    end
    return (string.match(where, "^([^,]+)")) or where
end

---A trader as a list names it: the place first, since that is where to go and what a narrow
---column keeps of it.
---@param name string the guild's name
---@param where string|nil
---@return string "Mournhold - Kiosk Kings"; the name alone where no place is known
function ScanUtils.Label(name, where)
    local place = ScanUtils.Place(where)
    return place and (place .. " - " .. name) or name
end

---A trader as a tooltip's line of its own names it (0.30.0; the user, 2026-12-06: "For location,
---you can remove the prefix, so just show the city: guild name").
---@param name string the guild's name
---@param where string|nil
---@return string "Mournhold: Kiosk Kings"; the name alone where no place is known
function ScanUtils.PlaceLine(name, where)
    local place = ScanUtils.Place(where)
    return place and (place .. ": " .. name) or name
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
---@param maxOthers integer scans to keep of traders that are not the player's own guilds
---@param own table<integer, boolean>|nil the player's own guilds
---@param maxAll integer|nil scans to keep in all (no limit where nil)
---@param maxBytes integer|nil what the scans kept may take in all (no limit where nil)
---@param bytesOf (fun(record: GuildSalesLedgerTrader): integer)|nil what a scan takes
---@return integer[] the traders to drop: other traders' scans, the oldest first, then the player's own guilds', the oldest first
function ScanUtils.Overflow(traders, keepId, maxOthers, own, maxAll, maxBytes, bytesOf)
    own = own or {}
    local others, owns = {}, {}
    for guildId in pairs(traders) do
        if guildId ~= keepId then
            local list = own[guildId] and owns or others
            list[#list + 1] = guildId
        end
    end
    local function older(a, b)
        local atA, atB = traders[a].at or 0, traders[b].at or 0
        if atA ~= atB then
            return atA < atB
        end
        return a < b
    end
    table.sort(others, older)
    table.sort(owns, older)
    local kept = #others + #owns + 1
    local bytes = 0
    if maxBytes and bytesOf then
        for _, record in pairs(traders) do
            bytes = bytes + bytesOf(record)
        end
    end
    local function tooMany()
        return (maxAll and kept > maxAll) or (maxBytes and bytesOf and bytes > maxBytes) or false
    end
    local drop = {}
    local function take(guildId)
        drop[#drop + 1] = guildId
        kept = kept - 1
        if maxBytes and bytesOf then
            bytes = bytes - bytesOf(traders[guildId])
        end
    end
    local overOthers = #others + (own[keepId] and 0 or 1) - maxOthers
    for _, guildId in ipairs(others) do
        if overOthers <= 0 and not tooMany() then
            break
        end
        take(guildId)
        overOthers = overOthers - 1
    end
    for _, guildId in ipairs(owns) do
        if not tooMany() then
            break
        end
        take(guildId)
    end
    return drop
end

---How a scan stands, in a word or two, for the scans' table.
---@param record GuildSalesLedgerTrader
---@param resumePage integer|nil the page it would be taken up at now
---@return string "whole store", "resume at page 38", "stopped at page 38"
function ScanUtils.StateText(record, resumePage)
    if record.done then
        return "whole store"
    elseif resumePage then
        return string.format("resume at page %d", resumePage)
    end
    return string.format("stopped at page %d", (record.pages or 0) + 1)
end

---What the scans' table says beside a trader's row.
---@param row table { name, record, own: boolean, resumePage: integer|nil, bytes: integer, compared: table|nil the last comparison with an earlier scan (GoneUtils) }
---@param now integer
---@return string
function ScanUtils.Details(row, now)
    local record = row.record
    local lines = {
        string.format("Scanned %s%s", QueryUtils.Ago(now - (record.at or now)), record.where and (" in " .. record.where) or ""),
        string.format("%s listing(s) on %s page(s)", QueryUtils.Number(record.n or 0), QueryUtils.Number(record.pages or 0)),
        string.format("%s item(s), %s seller(s)", QueryUtils.Number(#record.items), QueryUtils.Number(#record.sellers)),
        string.format("About %.2f MB of add-on memory", row.bytes / (1024 * 1024)),
        "",
    }
    if record.done then
        lines[#lines + 1] = "The scan ran to the store's last page."
    elseif row.resumePage then
        lines[#lines + 1] = string.format("The scan stopped early. At this trader, Resume Scan takes it up at page %d.", row.resumePage)
    else
        lines[#lines + 1] = string.format("The scan stopped early, after page %s: the rest of the store is not in it. Scan Trader there reads it afresh.", QueryUtils.Number(record.pages or 0))
    end
    if row.own then
        lines[#lines + 1] = "A guild of yours: its sales are in the ledger by themselves; this scan is what its store had for sale."
    end
    lines[#lines + 1] = ""
    if row.compared and row.compared.at == record.at then
        lines[#lines + 1] = GSL.GoneUtils.Sentence(row.compared)
    elseif not record.done then
        lines[#lines + 1] = "Not compared with the scan before it: that waits for a scan of the whole store."
    else
        lines[#lines + 1] = "The first scan of this store: the next one says what has gone from it since."
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Its Listings shows what the scan holds."
    return table.concat(lines, "\n")
end

---@param usedMb number|nil add-on memory in use, all add-ons together
---@param stopMb number where a scan stops and does not begin
---@return string|nil what to say where a scan would not begin now
function ScanUtils.WaitText(usedMb, stopMb)
    if not usedMb or usedMb < stopMb then
        return nil
    end
    return string.format("A scan does not begin while add-on memory is at %d MB or more, and it is at %d: close the game and start it again (a UI reload leaves the memory standing).", stopMb, math.floor(usedMb))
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

---Take one listing out of a scan: the one of an item, a stack, a price and a seller (the time it
---runs out is not asked, since the game says only what is left of it now).
---@param record GuildSalesLedgerTrader changed in place
---@param item integer the item's position in the scan's item list
---@param stack integer
---@param price integer
---@param seller integer the seller's position in the scan's seller list; 0: none
---@return boolean removed
function ScanUtils.Remove(record, item, stack, price, seller)
    local prefix = string.format("%d,%d,%d,", item, stack, price)
    for index, block in ipairs(record.blocks) do
        local from = 1
        while true do
            local first, last = string.find(block, prefix, from, true)
            if not first then
                break
            end
            local ending = string.find(block, ";", last, true)
            if not ending then
                break
            end
            -- At a listing's start, and of that seller: "item,stack,price,time;" has none, "...,time,seller;" has one.
            if first == 1 or string.byte(block, first - 1) == 59 then
                local sellerText = string.match(string.sub(block, last + 1, ending), "^%d+,(%d+);$")
                if (tonumber(sellerText) or 0) == seller then
                    record.blocks[index] = string.sub(block, 1, first - 1) .. string.sub(block, ending + 1)
                    record.n = math.max(0, (record.n or 1) - 1)
                    if type(record.by) == "number" then
                        record.by = math.max(0, record.by - (ending - first + 1))
                    end
                    return true
                end
            end
            from = ending + 1
        end
    end
    return false
end

---What a scan costs in Lua memory, roughly.
---@param record GuildSalesLedgerTrader
---@return integer bytes
function ScanUtils.Bytes(record)
    -- A scan that has ended does not change: what it takes is worked out once (ScanUtils.Seal),
    -- since adding up a round's item lists is a walk over hundreds of thousands of strings.
    if type(record.by) == "number" then
        return record.by
    end
    local bytes = StoreUtils.BytesOf(record.items) + StoreUtils.BytesOf(record.sellers) + StoreUtils.BytesOf(record.blocks) + 32 * #record.blocks
    -- A scan that stopped early carries the scan it took the place of (ScanActions).
    if ScanUtils.Valid(record.base) then
        bytes = bytes + ScanUtils.Bytes(record.base)
    end
    return bytes
end

---A scan has ended: what it takes is kept with it.
---@param record GuildSalesLedgerTrader
function ScanUtils.Seal(record)
    record.by = nil
    record.by = ScanUtils.Bytes(record)
end

-- Listings a page of search results holds.
ScanUtils.PAGE_SIZE = 100

---How far a scan is, going by what the store held when it was last read whole (the user,
---2026-12-05: "a progress bar while a scan is happening, based on the last number of listings
---that that guild trader had").
---@param read integer listings read so far
---@param expected integer|nil listings the scan before held; nil: there was none
---@param pagesRun integer pages read in this run
---@param elapsedMs integer since this run began
---@return number|nil fraction 0 to 1; nil where nothing says how big the store is
---@return integer|nil secondsLeft
function ScanUtils.Estimate(read, expected, pagesRun, elapsedMs)
    if not expected or expected <= 0 then
        return nil, nil
    end
    -- The store may have grown since: a scan past what was expected stands just short of done.
    local fraction = math.min(0.99, read / expected)
    local secondsLeft = nil
    if pagesRun > 0 and elapsedMs > 0 then
        local pagesLeft = math.max(0, math.ceil((expected - read) / ScanUtils.PAGE_SIZE))
        secondsLeft = math.floor(pagesLeft * (elapsedMs / pagesRun) / 1000 + 0.5)
    end
    return fraction, secondsLeft
end

---@param expected integer|nil
---@param fraction number|nil ScanUtils.Estimate's
---@param secondsLeft integer|nil
---@return string "of about 5,100, 24%, about 2 min left"; "" where there is no estimate
function ScanUtils.EstimateText(expected, fraction, secondsLeft)
    if not fraction then
        return ""
    end
    local left = ""
    if secondsLeft then
        left = secondsLeft >= 90 and string.format(", about %d min left", math.floor(secondsLeft / 60 + 0.5))
            or secondsLeft >= 10 and string.format(", about %d s left", math.floor(secondsLeft / 10 + 0.5) * 10) or ", nearly done"
    end
    return string.format("of about %s, %d%%%s", QueryUtils.Number(expected), math.floor(fraction * 100), left)
end

---What the results list says while a page is awaited.
---@param name string the guild's name
---@param record GuildSalesLedgerTrader the scan so far
---@param estimate string|nil ScanUtils.EstimateText's
---@return string
function ScanUtils.ProgressText(name, record, estimate)
    return string.format("Scanning %s: %s read%s. Back stops it and keeps them.", name, ScanUtils.Size(record), (estimate and estimate ~= "") and (" (" .. estimate .. ")") or "")
end

GSL.ScanUtils = ScanUtils
