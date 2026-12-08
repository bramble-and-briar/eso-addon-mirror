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
-- search, so one of his own goes only when no other trader's is left to go.
-- No scan goes for the number of them kept (the user, 2026-12-06 about 21:52: "Okay, let's not
-- have a limit on the amount of traders that we can store."; through 0.33.4 at most 60 were kept,
-- MAX_SCANS and MAX_OTHERS, and he met `LAST SCANNED never` at traders scanned the day before).
-- The room they take is the one bound (the user, 2026-12-06: "it's fine to have safeguards in the
-- code against hitting the limit"): in the packed form a scan of 4,300 listings takes about
-- 0.07 MB, so some 230 of that size fit where about 70 did.
ScanUtils.MAX_BYTES = 16 * 1024 * 1024

local MAX_NAME_LENGTH = 60

-- From the storage rework (the user, 2026-12-06 15:20: "our main priority is going to be the
-- memory usage"), a scan is written in the packed form (StoreUtils.EncodeListing), marked v = 2:
--   { v = 2, name, at, t0 (its start, a whole minute: each listing's end is kept in minutes after
--     it), pages, n, done, seams?, ni (items it was written with), ns (sellers), blocks, bn, bo
--     (per block the latest and earliest end), sellers = { "name;name;...", ... } (packed text
--     under 1,800 bytes, a name's place its order), base?, foundAt?, foundLo?, by? }
-- Its listings name an item by its place in the one item list (Store.Dict) and keep no list of
-- their own, nor any place where the store stood (the user, 2026-12-06 15:50: "we shouldn't be
-- storing the city that we found a listing in"). A scan in today's form (items and sellers as
-- lists of their own, saved before 0.34.0) is read as it always was and never converted; nothing
-- writes that form any more.

---@param record any
---@return boolean the record is in the packed form
function ScanUtils.IsPacked(record)
    return type(record) == "table" and record.v == 2
end

---@param name string the guild's name
---@param t0 integer when the scan begins (seconds since 1970): its listings' ends are kept in minutes after it
---@return GuildSalesLedgerTrader an empty scan in the packed form
function ScanUtils.NewRecord(name, t0)
    name = tostring(name or "")
    if #name > MAX_NAME_LENGTH then
        name = string.sub(name, 1, MAX_NAME_LENGTH)
    end
    t0 = math.floor(tonumber(t0) or 0)
    return { v = 2, name = name, at = 0, t0 = t0 - t0 % 60, pages = 0, n = 0, done = false, ni = 0, ns = 0, sellers = {}, blocks = {}, bn = {}, bo = {} }
end

---@param record GuildSalesLedgerTrader
---@return string[] the item list its listings name items by: the one item list for a scan in the packed form, its own for one in today's form
function ScanUtils.ItemsOf(record)
    if record.v == 2 then
        return GSL.Store.Dict()
    end
    return record.items
end

---@param record GuildSalesLedgerTrader
---@return integer items it was written with
function ScanUtils.ItemCount(record)
    if record.v == 2 then
        return record.ni or 0
    end
    return #record.items
end

---@param record GuildSalesLedgerTrader
---@return integer sellers
function ScanUtils.SellerCount(record)
    if record.v == 2 then
        return record.ns or 0
    end
    return #record.sellers
end

---@param name string a seller's name
---@return string the name as packed text holds it: a semicolon, which ends a name there, becomes a comma
function ScanUtils.PackName(name)
    return (string.gsub(name, ";", ","))
end

---Add names to a scan's packed sellers: the last string is filled first, none passes 1,800 bytes.
---@param sellers string[] the scan's packed text, changed in place
---@param names string[] names, packed (PackName)
function ScanUtils.AppendSellers(sellers, names)
    if #names == 0 then
        return
    end
    local k = #sellers
    local parts, size = {}, 0
    if k > 0 then
        parts[1], size = sellers[k], #sellers[k]
    else
        k = 1
    end
    for _, name in ipairs(names) do
        local entry = name .. ";"
        if size > 0 and size + #entry > StoreUtils.BLOCK_LIMIT then
            sellers[k] = table.concat(parts)
            k, parts, size = k + 1, {}, 0
        end
        parts[#parts + 1] = entry
        size = size + #entry
    end
    sellers[k] = table.concat(parts)
end

---@param list string[] names, as today's form keeps them
---@return string[] the same as packed text
function ScanUtils.PackNames(list)
    local names = {}
    for index, name in ipairs(list) do
        names[index] = ScanUtils.PackName(tostring(name))
    end
    local sellers = {}
    ScanUtils.AppendSellers(sellers, names)
    return sellers
end

---Call `each(place, name)` for every seller of a scan, in place order.
---@param record GuildSalesLedgerTrader
---@param each fun(place: integer, name: string)
function ScanUtils.EachSeller(record, each)
    if record.v ~= 2 then
        for place, name in ipairs(record.sellers) do
            each(place, name)
        end
        return
    end
    local place = 0
    for _, block in ipairs(record.sellers) do
        for name in string.gmatch(block, "([^;]*);") do
            place = place + 1
            each(place, name)
        end
    end
end

---@param block string packed names
---@return integer names in it
local function NamesIn(block)
    local count, from = 0, 1
    while true do
        local stop = string.find(block, ";", from, true)
        if not stop then
            return count
        end
        count, from = count + 1, stop + 1
    end
end

---@param record GuildSalesLedgerTrader
---@param place integer
---@return string|nil the seller's name at that place
function ScanUtils.SellerName(record, place)
    if record.v ~= 2 then
        return record.sellers[place]
    end
    if type(place) ~= "number" or place < 1 then
        return nil
    end
    local count = 0
    for _, block in ipairs(record.sellers) do
        local from = 1
        while true do
            local stop = string.find(block, ";", from, true)
            if not stop then
                break
            end
            count = count + 1
            if count == place then
                return string.sub(block, from, stop - 1)
            end
            from = stop + 1
        end
    end
    return nil
end

---A name's place among a scan's sellers (the player's own, to leave his listings out): in the
---packed form a search of a few strings, nothing made a name.
---@param record GuildSalesLedgerTrader
---@param name string|nil
---@return integer place 0 where the name is not among them
function ScanUtils.SellerPlace(record, name)
    if type(name) ~= "string" or name == "" then
        return 0
    end
    if record.v ~= 2 then
        for place, each in ipairs(record.sellers) do
            if each == name then
                return place
            end
        end
        return 0
    end
    local needle, base = ScanUtils.PackName(name) .. ";", 0
    for _, block in ipairs(record.sellers) do
        local from = 1
        while true do
            local first = string.find(block, needle, from, true)
            if not first then
                break
            end
            if first == 1 or string.byte(block, first - 1) == 59 then
                return base + NamesIn(string.sub(block, 1, first - 1)) + 1
            end
            from = first + 1
        end
        base = base + NamesIn(block)
    end
    return 0
end

---Call `each(item, stack, price, end, seller)` for every listing of a scan, in either form.
---@param record GuildSalesLedgerTrader
---@param each function
function ScanUtils.EachListing(record, each)
    local t0 = record.v == 2 and record.t0 or nil
    for _, block in ipairs(record.blocks) do
        StoreUtils.EachSale(block, each, t0)
    end
end

---Call `each(item, text)` for every item a scan lists, an item once (its own list in today's form;
---in the packed form read off its listings' first three digits).
---@param record GuildSalesLedgerTrader
---@param each fun(item: integer, text: string)
function ScanUtils.EachItem(record, each)
    if record.v ~= 2 then
        for item, text in ipairs(record.items) do
            each(item, text)
        end
        return
    end
    local dict, met = GSL.Store.Dict(), {}
    for _, block in ipairs(record.blocks) do
        for p = 1, #block - 14, 15 do
            local item = StoreUtils.ReadDigits(block, p, 3)
            if not met[item] then
                met[item] = true
                local text = dict[item]
                if type(text) == "string" and text ~= "" then
                    each(item, text)
                end
            end
        end
    end
end

local MAX_WHERE_LENGTH = 60

---A place and its zone as one text: where a trader stands, from Smart Trader's city and zone (GSL.Place;
---through 0.32.0 where the player stood when a scan began, from what the game called the place and its zone).
---@param place string|nil the city ("Mournhold")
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

---A trader as a tooltip, or the words beside a row, names it: two lines of their own, the place
---and under it the guild's name, with no label and no colon (0.32.0; the user, 2026-12-06: "Also,
---when we're rendering tooltips, the location still takes up 2 lines, so I'm thinking just format
---it with the location on one line and the guild name on the next line."). Each is a line the
---caller adds by itself, so the tooltip lays each out as a row of its own (the game's
---ZO_TooltipSection:AddLine makes a label a call, set under the last). Through 0.31.0 it was one
---line, "Mournhold: Kiosk Kings" (ScanUtils.PlaceLine; the user, 2026-12-06: "For location, you
---can remove the prefix, so just show the city: guild name"), which a console's tooltip broke
---in two wherever its width ran out: superseded by the words above for how it is written, and
---still what says there is no "Location:" before it.
---@param name string the guild's name
---@param where string|nil
---@return string[] { "Mournhold", "Kiosk Kings" }; the name alone, one line, where no place is known
function ScanUtils.PlaceLines(name, where)
    local place = ScanUtils.Place(where)
    if place then
        return { place, name }
    end
    return { name }
end

---@param record any what the saved variables hold for a trader
---@return boolean it has a scan's shape
function ScanUtils.Valid(record)
    return type(record) == "table" and type(record.sellers) == "table" and type(record.blocks) == "table"
        and type(record.bn) == "table" and type(record.bo) == "table" and type(record.n) == "number" and type(record.at) == "number"
        and ((record.v == 2 and type(record.t0) == "number") or (record.v == nil and type(record.items) == "table"))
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
    -- (As read: a scan the daily pass shed holds fewer than it read, ScanUtils.ReadCount.)
    return ScanUtils.ReadCount(new) >= ScanUtils.ReadCount(old)
end

-- ---------------------------------------------------------------- an old scan sheds what has run out
-- The daily pass (DailyActions; the user, 2026-12-06 15:20: "occasional (daily) migrations where
-- we discard old data"; 15:44: "the bulk of our data is tracking the listings that haven't sold
-- yet in Traders, so that subsequent scans can infer whether the item sold or not"). A scan of
-- the last FRESH_S is whole: it is what the price rule reads as current listings. An older one
-- keeps every listing that still runs and, once SHED_SHARE of what it holds has run out, is
-- written again without the ones that have: no reader counts a run-out listing (each skips a
-- listing whose end is past: FinderActions' `time < now`, FinderUtils' and MarketUtils'
-- `>= now`), and a comparison with the store's next scan counts it as ran out, never as gone
-- (GoneUtils.Compare), so their number is kept as `ended` and a comparison adds it back.
ScanUtils.FRESH_S = 3 * 86400       -- the price rule's fresh line (the design study's FRESH_S)
ScanUtils.SHED_SHARE = 0.15
-- Shed only what ran out this long before the pass: a comparison matches a listing to one of the
-- later scan whose end lies within an hour of it (GoneUtils.TOLERANCE_S), and a scan stopped
-- early may be taken up and ended within half an hour (ScanActions' RESUME_S) with pages read
-- before the pass. A listing past both can match nothing a later scan holds: shedding it leaves
-- every comparison as it was.
ScanUtils.SHED_MARGIN_S = 2 * 3600

---@param record GuildSalesLedgerTrader
---@return integer the listings the scan read (less what the player bought from it): what it holds, and what the daily pass shed of it
function ScanUtils.ReadCount(record)
    return (record.n or 0) + (record.ended or 0)
end

---@param record GuildSalesLedgerTrader in the packed form
---@param cut integer seconds since 1970
---@return integer listings whose end is before `cut`, read off their three digits (nothing is made)
function ScanUtils.Ended(record, cut)
    if record.v ~= 2 then
        return 0
    end
    local R, t0, ended = StoreUtils.ReadDigits, record.t0, 0
    for _, block in ipairs(record.blocks) do
        for p = 1, #block - 14, 15 do
            if t0 + R(block, p + 10, 3) * 60 < cut then
                ended = ended + 1
            end
        end
    end
    return ended
end

---@param record any
---@param now integer
---@param cut integer|nil where its listings count as run out (now less SHED_MARGIN_S where nil)
---@return boolean a scan in the packed form past FRESH_S with SHED_SHARE or more of what it holds run out
function ScanUtils.Sheds(record, now, cut)
    if not (ScanUtils.Valid(record) and record.v == 2) or now - record.at <= ScanUtils.FRESH_S or (record.n or 0) <= 0 then
        return false
    end
    local ended = ScanUtils.Ended(record, cut or (now - ScanUtils.SHED_MARGIN_S))
    return ended > 0 and ended >= ScanUtils.SHED_SHARE * record.n
end

---Write a scan's blocks again without the listings whose end is before `cut`, their number added
---to `ended`; each block's latest and earliest end read off what stays. Its size is sealed by its
---caller (a base's is part of the scan that carries it).
---CLEANUP PASS (the drop of master writs saved before 0.34.0, DailyActions): with `places`, the
---listings whose item's place it names leave too, counted apart and not as run out (`ended` is
---what a comparison counts as there before and run out).
---@param record GuildSalesLedgerTrader in the packed form, changed in place
---@param cut integer|nil nil: no listing is shed for its end
---@param places table<integer, any>|nil places of the one item list whose listings leave
---@return integer shed
---@return integer dropped the listings of `places`
function ScanUtils.Shed(record, cut, places)
    local R, t0, size, per = StoreUtils.ReadDigits, record.t0, 15, 120
    local blocks, bn, bo = {}, {}, {}
    local parts, count, newest, oldest, shed, dropped = {}, 0, nil, nil, 0, 0
    for _, block in ipairs(record.blocks) do
        local runFrom = nil
        for p = 1, #block - size + 1, size do
            local ending = t0 + R(block, p + 10, 3) * 60
            local drop = places ~= nil and places[R(block, p, 3)] ~= nil
            if drop or (cut and ending < cut) then
                if runFrom then
                    parts[#parts + 1] = string.sub(block, runFrom, p - 1)
                    runFrom = nil
                end
                if drop then
                    dropped = dropped + 1
                else
                    shed = shed + 1
                end
            else
                runFrom = runFrom or p
                count = count + 1
                newest = (newest and newest > ending) and newest or ending
                oldest = (oldest and oldest < ending) and oldest or ending
                if count == per then
                    parts[#parts + 1] = string.sub(block, runFrom, p + size - 1)
                    blocks[#blocks + 1], bn[#bn + 1], bo[#bo + 1] = table.concat(parts), newest, oldest
                    parts, count, newest, oldest, runFrom = {}, 0, nil, nil, nil
                end
            end
        end
        if runFrom then
            parts[#parts + 1] = string.sub(block, runFrom)
        end
    end
    if count > 0 then
        blocks[#blocks + 1], bn[#bn + 1], bo[#bo + 1] = table.concat(parts), newest, oldest
    end
    if shed + dropped == 0 then
        return 0, 0
    end
    record.blocks, record.bn, record.bo = blocks, bn, bo
    record.n = math.max(0, (record.n or 0) - shed - dropped)
    if shed > 0 then
        record.ended = (record.ended or 0) + shed
    end
    return shed, dropped
end

---@param traders table<integer, GuildSalesLedgerTrader>
---@param now integer seconds since 1970
---@return integer[] the traders whose scan is too old to hold a listing still for sale, or is no scan
---(A scan that is or carries an older form is passed over: StoreUtils, "older forms".)
function ScanUtils.Outdated(traders, now)
    local ids = {}
    for guildId, record in pairs(traders) do
        if not ScanUtils.Valid(record) or (not StoreUtils.OlderScan(record) and now - record.at > ScanUtils.MAX_AGE_S) then
            ids[#ids + 1] = guildId
        end
    end
    table.sort(ids)
    return ids
end

---@param traders table<integer, GuildSalesLedgerTrader>
---@param keepId integer the trader just scanned, never dropped
---@param own table<integer, boolean>|nil the player's own guilds
---@param maxBytes integer|nil what the scans kept may take in all (no limit where nil: none goes)
---@param bytesOf (fun(record: GuildSalesLedgerTrader): integer)|nil what a scan takes
---@return integer[] the traders to drop: other traders' scans, the oldest first, then the player's own guilds', the oldest first
function ScanUtils.Overflow(traders, keepId, own, maxBytes, bytesOf)
    own = own or {}
    local others, owns = {}, {}
    for guildId, record in pairs(traders) do
        -- (A scan that is or carries an older form is passed over, neither dropped nor counted for room: StoreUtils,
        -- "older forms".)
        if guildId ~= keepId and not StoreUtils.OlderScan(record) then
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
    local bytes = 0
    if maxBytes and bytesOf then
        for _, record in pairs(traders) do
            if not StoreUtils.OlderScan(record) then
                bytes = bytes + bytesOf(record)
            end
        end
    end
    local function tooMany()
        return (maxBytes and bytesOf and bytes > maxBytes) or false
    end
    local drop = {}
    local function take(guildId)
        drop[#drop + 1] = guildId
        if maxBytes and bytesOf then
            bytes = bytes - bytesOf(traders[guildId])
        end
    end
    for _, guildId in ipairs(others) do
        if not tooMany() then
            break
        end
        take(guildId)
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
    if record.live then
        -- (gsl-livescan: the scan under way, ScanUtils.LiveRecord's, and the page it is on.)
        return string.format("scanning, page %d", (record.pages or 0) + 1)
    elseif record.done then
        return "whole store"
    elseif resumePage then
        return string.format("resume at page %d", resumePage)
    end
    return string.format("stopped at page %d", (record.pages or 0) + 1)
end

-- ---------------------------------------------------------------- the scan under way, on the Scans (gsl-livescan)
-- James, 2026-12-07: "The last scanned says "now" while the scan is running, and when I tab over to scans, the current
-- guild is not at the top, that's kind of like a discrepancy". A scan under way is its trader's one row of the Scans,
-- the first whatever their order, marked scanning; its Scanned is the scan kept before it, which stands until it ends.

---The scan under way as the Scans show it: its own figures (listings, items, sellers, pages read so far), the time of
---the scan kept before it (`at`, nil where none is kept), and `live`, which StateText reads. A copy of its fields: the
---scan's record itself is left as it is.
---@param record GuildSalesLedgerTrader the scan under way
---@param keptAt integer|nil when the scan kept of its trader was taken
---@return table
function ScanUtils.LiveRecord(record, keptAt)
    return { v = record.v, name = record.name, at = keptAt, t0 = record.t0, pages = record.pages, n = record.n, ended = record.ended, done = false, ni = record.ni, ns = record.ns,
        items = record.items, sellers = record.sellers, blocks = record.blocks, bn = record.bn, bo = record.bo, live = true }
end

---The scan under way's row first among the rows shown, whatever their order (the rest keep theirs).
---@param entries table[] the table's entries, `entry.row` a row of Scan.Rows; changed in place
function ScanUtils.LiveFirst(entries)
    for index, entry in ipairs(entries) do
        if type(entry.row) == "table" and entry.row.live then
            table.remove(entries, index)
            table.insert(entries, 1, entry)
            return
        end
    end
end

---When a trader was last scanned, for the footer of its screen: the scan kept, and while one runs "scanning now"
---after it (never "now" alone, as if a scan had ended).
---@param record GuildSalesLedgerTrader|nil the scan kept of the trader
---@param droppedAt integer|nil when its scan, dropped for room, was taken
---@param scanning boolean a scan of the trader is under way
---@param now integer
---@return string "3 h ago", "3 h ago, stopped early", "3 d ago, no longer kept", "never"; "3 h ago, scanning now"
function ScanUtils.LastScannedText(record, droppedAt, scanning, now)
    local text = (record and (record.at or 0) > 0) and (QueryUtils.Ago(math.max(0, now - record.at)) .. (record.done and "" or ", stopped early"))
        or droppedAt and (QueryUtils.Ago(math.max(0, now - droppedAt)) .. ", no longer kept") or "never"
    return scanning and (text .. ", scanning now") or text
end

---What the scans' table says beside a trader's row.
---@param row table { name, record, where: string|nil (Smart Trader's place, Scan.Rows), own: boolean, resumePage: integer|nil, bytes: integer, compared: table|nil the last comparison with an earlier scan (GoneUtils) }
---@param now integer
---@return string
function ScanUtils.Details(row, now)
    local record = row.record
    if row.live then
        -- (gsl-livescan, 2026-12-07.) The trader being scanned: how far the scan is, the scan kept before it, and what
        -- has gone from that one so far, page by page (GoneUtils.RunningWords, provisional until the scan's end).
        -- When it was last scanned: the footer's own words (row.lastScanned, Scan.Rows: LastScannedText).
        local last = row.lastScanned or ((record.at or 0) > 0 and QueryUtils.Ago(math.max(0, now - record.at)) or "never")
        local before = (record.at or 0) > 0
        return table.concat({
            string.format("Scanning now: %s so far%s", ScanUtils.Size(record), row.where and (" in " .. row.where) or ""),
            last == "never" and "Never scanned before."
                or string.format(before and "Last scanned %s: that scan stands until this one ends." or "Last scanned %s.", last),
            "",
            row.live.words or "",
        }, "\n")
    end
    local lines = {
        string.format("Scanned %s%s", QueryUtils.Ago(now - (record.at or now)), row.where and (" in " .. row.where) or ""),
        string.format("%s listing(s) on %s page(s)", QueryUtils.Number(ScanUtils.ReadCount(record)), QueryUtils.Number(record.pages or 0)),
        string.format("%s item(s), %s seller(s)", QueryUtils.Number(ScanUtils.ItemCount(record)), QueryUtils.Number(ScanUtils.SellerCount(record))),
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
    -- (gsl-demand part 3, 2026-12-07: the trader's traffic, Scan.Rows' words of Gone.Traffic, from every rescan kept of it.)
    if row.trafficWords then
        lines[#lines + 1] = row.trafficWords
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "View Listings shows what the scan holds."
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

---A time stamp as a date and clock in UTC, for the log (the game gives an add-on no time zone to write a stamp in).
---@param stamp integer seconds since 1970-01-01 UTC
---@return string "2026-12-07 16:04 UTC"
function ScanUtils.UtcText(stamp)
    local seconds = math.floor(tonumber(stamp) or 0)
    local days, inDay = math.floor(seconds / 86400), seconds % 86400
    -- Days to a civil date (Howard Hinnant's days_from_civil, inverted).
    local z = days + 719468
    local era = math.floor(z / 146097)
    local doe = z - era * 146097
    local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
    local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
    local mp = math.floor((5 * doy + 2) / 153)
    local day = doy - math.floor((153 * mp + 2) / 5) + 1
    local month = mp < 10 and mp + 3 or mp - 9
    local year = yoe + era * 400 + (month <= 2 and 1 or 0)
    return string.format("%04d-%02d-%02d %02d:%02d UTC", year, month, day, math.floor(inDay / 3600), math.floor(inDay % 3600 / 60))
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
    return string.format("%s listing(s) on %s page(s)", QueryUtils.Number(ScanUtils.ReadCount(record)), QueryUtils.Number(record.pages or 0))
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
    if record.v == 2 then
        -- In the packed form: the listing whose item, stack and price (its first ten bytes) and
        -- seller (its last two) are those, at a listing's start.
        local text = StoreUtils.EncodeListing(item, stack, price, record.t0, seller, record.t0)
        if not text then
            return false
        end
        local head, tail = string.sub(text, 1, 10), string.sub(text, 14, 15)
        for index, block in ipairs(record.blocks) do
            local from = 1
            while true do
                local first = string.find(block, head, from, true)
                if not first then
                    break
                end
                if (first - 1) % 15 == 0 and string.sub(block, first + 13, first + 14) == tail then
                    record.blocks[index] = string.sub(block, 1, first - 1) .. string.sub(block, first + 15)
                    record.n = math.max(0, (record.n or 1) - 1)
                    if type(record.by) == "number" then
                        record.by = math.max(0, record.by - 15)
                    end
                    return true
                end
                from = first + 1
            end
        end
        return false
    end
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
    -- In the packed form its listings, its sellers' text and each block's two times (16 bytes a
    -- slot), with its four tables; its items are the one item list's, counted once (Store.Totals).
    local bytes = record.v == 2 and StoreUtils.BytesOf(record.sellers) + StoreUtils.BytesOf(record.blocks) + 32 * #record.blocks + 4 * 64
        or StoreUtils.BytesOf(record.items) + StoreUtils.BytesOf(record.sellers) + StoreUtils.BytesOf(record.blocks) + 32 * #record.blocks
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

-- A store's size where no scan kept says it and none can be asked of the game (a search's
-- results say their page and whether more follow, never a total).
ScanUtils.TYPICAL_LISTINGS = 3000
-- The least the yardstick of such a scan is, whatever the scans kept whole hold: against one
-- small store kept whole (40 listings) the bars stood nearly full at the first page and still
-- from the second (review, 2026-12-06).
ScanUtils.TYPICAL_LEAST = 1000

---How far the bars show a scan of a store whose size nothing says: it grows with every page and
---never fills (a store of the typical size ends at four fifths, one twice that at 96%; from
---about three times that it stands at 99%, where a known store's share stops too:
---ScanUtils.Estimate). 0.31.1;
---the user, 2026-12-06, of the faint fill the whole width that stood there before: "the progress
---bar is literally not even working right now. I can see the numbers updating, but the progress
---bar somehow got removed or broken. It's also a random brown-yellow color instead of the gold
---color that it's always been."
---@param read integer listings read so far
---@param typical integer listings a store usually holds
---@return number fraction 0 to 0.99
function ScanUtils.Creep(read, typical)
    return math.min(0.99, 1 - 0.2 ^ (math.max(0, read) / math.max(1, typical)))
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
