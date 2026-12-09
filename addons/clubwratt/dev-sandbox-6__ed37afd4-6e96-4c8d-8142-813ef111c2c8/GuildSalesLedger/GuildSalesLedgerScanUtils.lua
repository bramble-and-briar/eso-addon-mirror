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
    -- (The name found first, by string.find alone; the names before it counted only where it is found. Through 0.54.0
    -- every block's names were counted on the way, one find a name: a scan's 2,000 to 3,000 names walked in Lua each
    -- time a reading came to a trader, which the maintained Market store's round does for every trader it reads:
    -- console-0540.md F1.)
    local needle = ScanUtils.PackName(name) .. ";"
    for b, block in ipairs(record.sellers) do
        local from = 1
        while true do
            local first = string.find(block, needle, from, true)
            if not first then
                break
            end
            if first == 1 or string.byte(block, first - 1) == 59 then
                local base = 0
                for k = 1, b - 1 do
                    base = base + NamesIn(record.sellers[k])
                end
                return base + NamesIn(string.sub(block, 1, first - 1)) + 1
            end
            from = first + 1
        end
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

---A scan's Full cell: when the store was last read whole, and, the State column gone (gsl-scans2), how a scan stands
---where it is no whole scan: a scan stopped early says so after its age, "resume" where a press at its trader takes it
---up at its page, "stopped" where Scan Trader reads it afresh; the scan under way says "scanning"; none kept,
---"never". James, 2026-12-08 about 17:36: "the state column, we might be able to remove that ... if we have a scan in
---progress, that one is also at the very top. That one on the tooltip is where you might render the progress status,
---like what page it's on and how many listings and stuff like that." The pages are in the tooltip (ScanUtils.Details).
---(Through 0.54.4 a State column: "scanning, p. 12", "resume at p. 38", "stopped at p. 38", blank for a whole scan.)
---@param record GuildSalesLedgerTrader|nil the scan kept (a row of no scan: nil)
---@param resumePage integer|nil the page it would be taken up at now
---@param now integer
---@return string "4 h", "4 h, resume", "4 h, stopped", "2 d, scanning" ("scanning" where none was kept before), "never"
function ScanUtils.FullText(record, resumePage, now)
    if type(record) ~= "table" then
        return "never"
    end
    local age = (record.at or 0) > 0 and QueryUtils.Span(math.max(0, now - record.at)) or nil
    if record.live then
        -- (Its age is the scan kept before it, which stands until this one ends: never "just now" while it runs, gsl-livescan.)
        return age and (age .. ", scanning") or "scanning"
    elseif record.done then
        return age or "never"
    end
    local word = resumePage and "resume" or "stopped"
    return age and (age .. ", " .. word) or word
end

---When a trader's new listings were last read: the later of the scan kept's own time and its last top-up. James,
---2026-12-08 about 17:51: "a full scan implies that a top up happened at that time as well, so the top up should never
---be blank, pretty much, if there's a full scan." (The Top-Up column through 0.54.4: the top-up alone, blank where none
---was or where it was older than the scan kept.) The scan under way's row reads the scan kept before it (`kept`).
---@param record GuildSalesLedgerTrader|nil the scan kept; nil: none
---@return integer|nil nil only where no scan is kept
function ScanUtils.NewAt(record)
    if type(record) ~= "table" or (record.at or 0) <= 0 then
        return nil
    end
    return math.max(record.at, ScanUtils.TopAt(record) or 0)
end

---@param record GuildSalesLedgerTrader|nil
---@return integer|nil when the scan kept was last topped up, where that is after its own time (`topAt`); nil otherwise
function ScanUtils.TopAt(record)
    local topAt = type(record) == "table" and type(record.topAt) == "number" and record.topAt or nil
    if not topAt or topAt <= (record.at or 0) then
        return nil
    end
    return topAt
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

-- ---------------------------------------------------------------- a scan's top-up (gsl-topup)
-- James, 2026-12-08 about 13:15: "Just sent you more logs of a guild that I scanned (ctrl alt defeated), where I only
-- scanned for new listings while the gold bar was up. As soon as it started showing green, I just canceled out of it.
-- When I checked our scans, there was no record of that partial scan happening." A scan read newest first and stopped
-- early, not kept in the place of the scan kept (that one holds more listings: ScanUtils.Keeps), adds to the scan kept
-- every listing it read that the scan kept does not hold (ScanActions' top-up). The scan kept's own time (`at`) stays:
-- it is still when the store was last read whole. When it was topped up is kept beside it, `topAt` (seconds since 1970;
-- absent on every scan before 0.55: read as no top-up), and said after its time: "14 h ago, new listings 2 min ago".

---@param record GuildSalesLedgerTrader
---@param now integer
---@return string ", new listings 2 min ago" where the scan was topped up after it was taken; "" otherwise
function ScanUtils.TopUpText(record, now)
    local topAt = type(record.topAt) == "number" and record.topAt or nil
    if not topAt or topAt <= (record.at or 0) then
        return ""
    end
    return ", new listings " .. QueryUtils.Ago(math.max(0, now - topAt))
end

---When a trader was last scanned, for the footer of its screen: the scan kept, and while one runs "scanning now"
---after it (never "now" alone, as if a scan had ended).
---@param record GuildSalesLedgerTrader|nil the scan kept of the trader
---@param droppedAt integer|nil when its scan, dropped for room, was taken
---@param scanning boolean a scan of the trader is under way
---@param now integer
---@return string "3 h ago", "3 h ago, stopped early", "3 d ago, no longer kept", "never"; "3 h ago, scanning now"
function ScanUtils.LastScannedText(record, droppedAt, scanning, now)
    local text = (record and (record.at or 0) > 0) and (QueryUtils.Ago(math.max(0, now - record.at)) .. (record.done and "" or ", stopped early") .. ScanUtils.TopUpText(record, now))
        or droppedAt and (QueryUtils.Ago(math.max(0, now - droppedAt)) .. ", no longer kept") or "never"
    return scanning and (text .. ", scanning now") or text
end

-- ---------------------------------------------------------------- the age of a whole scan, and the traders here (gsl-scansview)
-- James, 2026-12-08: "I think it would also be good if the rows were colored to show the last time a full scan happened,
-- so that we know how outdated it might be. I think just color coding of the rows could be useful there." The steps
-- follow how he works: a round of whole scans of the major traders once a day, quick visits between. A scan of this
-- round (under 6 h) is fresh; one of today (under a day: what the line counts as scanned today) is plain; one of a day
-- to 3 days is older, due again; past 3 days (where a scan begins to shed its run-out listings, Daily) it is old. The
-- age is the scan kept's own time (`at`: the store last read whole); a top-up (`topAt`) does not make it fresh.
-- (Not ScanUtils.FRESH_S, the price rule's 3 days a scan is read whole: these are the colours' alone.)
ScanUtils.TONE_FRESH_S, ScanUtils.TONE_TODAY_S, ScanUtils.TONE_OLDER_S = 6 * 3600, 86400, 3 * 86400

---@param at integer|nil the scan kept's own time; nil where none is kept
---@param now integer
---@return string "fresh", "today", "older", "old" or "never"
function ScanUtils.ScanTone(at, now)
    if type(at) ~= "number" or at <= 0 then
        return "never"
    end
    local age = now - at
    if age < ScanUtils.TONE_FRESH_S then
        return "fresh"
    elseif age < ScanUtils.TONE_TODAY_S then
        return "today"
    elseif age < ScanUtils.TONE_OLDER_S then
        return "older"
    end
    return "old"
end

---The pinned traders as a queue, the one most in need of a scan first (James, 2026-12-08 about 17:36: "I like your idea
---of treating it like a queue, where the ones most in need of a top-up or full scan are at the top."): never scanned
---whole first (none kept before a scan stopped early, each the oldest first), then the oldest whole scan first; among
---those scanned whole within the day, the one whose last scan or top-up is oldest first; his own guilds' traders not
---counted (ScanUtils.HereCounted) last. Alike, by name, then by id: strict.
---@param rows table[] { guildId, name, record|nil, counted: boolean|nil (nil: counted) }; sorted in place
---@param now integer
function ScanUtils.QueueOrder(rows, now)
    local function rank(row)
        local record = row.record
        if type(record) ~= "table" then
            return 1, 0
        elseif not record.done then
            return 2, record.at or 0
        elseif now - (record.at or 0) >= ScanUtils.TONE_TODAY_S then
            return 3, record.at or 0
        end
        return 4, ScanUtils.NewAt(record) or 0
    end
    table.sort(rows, function(a, b)
        local aOut, bOut = a.counted == false, b.counted == false
        if aOut ~= bOut then
            return bOut
        end
        local aGroup, aAt = rank(a)
        local bGroup, bAt = rank(b)
        if aGroup ~= bGroup then
            return aGroup < bGroup
        end
        if aAt ~= bAt then
            return aAt < bAt
        end
        if a.name ~= b.name then
            return a.name < b.name
        end
        return a.guildId < b.guildId
    end)
end

---@param record GuildSalesLedgerTrader|nil
---@param now integer
---@return boolean the scan kept read the store whole under a day ago (what the count of the traders here counts)
function ScanUtils.WholeToday(record, now)
    return type(record) == "table" and record.done == true and (record.at or 0) > 0 and now - record.at < ScanUtils.TONE_TODAY_S
end

---Whether a trader here is counted (the release gate's R1): the add-on never scans a guild of his by itself (a scan on
---arrival refuses a guild he is a member of), so a trader of his own guild counts only where he has scanned it whole
---under a day ago himself; any other trader always counts.
---@param own boolean a guild of the player's
---@param at integer|nil the scan kept's own time
---@param now integer
---@return boolean
function ScanUtils.HereCounted(own, at, now)
    return not own or (at ~= nil and now - at < ScanUtils.TONE_TODAY_S)
end

---@param row table a row of the Scans (Scan.Rows' or a trader of no scan)
---@param now integer
---@return boolean counted
function ScanUtils.RowCounted(row, now)
    return not row.own or ScanUtils.WholeToday(row.record, now)
end

---The line at a scan's end and in the trader's footer (James, 2026-12-08: "I need to know which of the traders around
---me are not full-scanned"), of the traders of the city he stands in (gsl-scans2): how many of those counted
---(ScanUtils.RowCounted: a guild of his own only where he scanned it whole today) were scanned whole today, and Next,
---the queue's first he can scan (not the one being scanned, never a guild of his own not counted), by its guild's name
---(no kiosk keeper's: James, 2026-12-08 about 17:36, "I don't need to know the name of the actual kiosk"), then its
---zone and its city.
---@param city string|nil the city he stands in
---@param rows table[] the traders here in the queue's order (ScanUtils.QueueOrder), the scan under way among them
---@param now integer
---@return string|nil "Mournhold: 2 of 5 scanned today (yours not counted). Next: Never Guild, Deshaan, Mournhold"; nil where none is here
---@return integer today how many counted were scanned whole under a day ago
---@return integer counted how many are counted
---@return string aside " (yours not counted)" where a trader of his own guilds was left out; "" otherwise
function ScanUtils.HereLine(city, rows, now)
    local today, counted, aside, nextRow = 0, 0, "", nil
    for index = 1, #rows do
        local row = rows[index]
        if not ScanUtils.RowCounted(row, now) then
            aside = " (yours not counted)"
        else
            counted = counted + 1
            local record = row.live and row.kept or row.record
            if ScanUtils.WholeToday(record, now) then
                today = today + 1
            elseif not nextRow and not row.live and not row.unnamed then
                nextRow = row       -- (the gate's S1: never a guild whose name is not known; the next it can name)
            end
        end
    end
    if not rows[1] then
        return nil, 0, 0, ""
    end
    local place = city or ""
    if counted == 0 then
        return string.format("%s: only your own guilds' traders here, none scanned whole today.", place), 0, 0, aside
    end
    local line = string.format("%s: %d of %d scanned today%s.", place, today, counted, aside)
    if nextRow then
        -- The guild, its zone, its district or city, and nothing else (James, 2026-12-08 about 17:49: "it needs to say the
        -- actual guild, just the guild, the zone, and the district, because I only see the guild names because of Smart
        -- Trader. I don't see the name of the actual kiosk").
        line = line .. " Next: " .. nextRow.name .. (nextRow.zone and (", " .. nextRow.zone) or "") .. (nextRow.city and nextRow.city ~= nextRow.zone and (", " .. nextRow.city) or "")
    end
    return line, today, counted, aside
end

---@param city string|nil
---@param zone string|nil
---@return string the name a trader of a guild whose name is not known is shown by (the gate's S1): its place
function ScanUtils.PlaceName(city, zone)
    local place = city or zone
    return place and ("Trader in " .. place) or "Trader, place not known"
end

---@param guildId integer
---@param standWords string|nil
---@return string the tooltip of such a trader's row: never scanned, where it stands, its guild's id (made once a reading)
function ScanUtils.UnnamedWords(guildId, standWords)
    return "Never scanned whole: no scan of this trader is kept.\n\n" .. (standWords or "") .. "\n\nIts guild's name is not known: guild id " .. tostring(guildId) .. "."
end

---What the scans' table says beside a trader's row.
---@param row table { name, record, where: string|nil (Smart Trader's place, Scan.Rows), own: boolean, resumePage: integer|nil, bytes: integer, compared: table|nil the last comparison with an earlier scan (GoneUtils) }
---@param now integer
---@return string
function ScanUtils.Details(row, now)
    local record = row.record
    -- (gsl-scans2, 2026-12-08: where its trader stood in the weeks before this one, after this week's line: one guild's
    -- entry read as the tooltip is laid out, Place.Before. James's words are at PastUtils.)
    local weeksBefore = row.guildId and GSL.Place and GSL.Place.Before(row.guildId, now) or nil
    if not record then
        -- (gsl-scansview: a trader of the small table Here that no scan is kept of: its words made once, Scan.ReadHere.)
        if weeksBefore then
            local stand = (row.standWords and (row.standWords .. "\n") or "") .. weeksBefore
            return row.unnamed and ScanUtils.UnnamedWords(row.guildId, stand) or ("Never scanned whole: no scan of this trader is kept.\n\n" .. stand)
        end
        return row.neverWords or ("Never scanned whole: no scan of this trader is kept.\n\n" .. (row.standWords or ""))
    end
    if row.live then
        -- (gsl-livescan, 2026-12-07.) The trader being scanned: how far the scan is, the scan kept before it, and what
        -- has gone from that one so far, page by page (GoneUtils.RunningWords, provisional until the scan's end).
        -- When it was last scanned: the footer's own words (row.lastScanned, Scan.Rows: LastScannedText).
        local last = row.lastScanned or ((record.at or 0) > 0 and QueryUtils.Ago(math.max(0, now - record.at)) or "never")
        local before = (record.at or 0) > 0
        -- (gsl-scans2: its progress first, where the State column said "scanning, p. 12" through 0.54.4. James, 2026-12-08
        -- about 17:36: "That one on the tooltip is where you might render the progress status, like what page it's on and
        -- how many listings and stuff like that.")
        local progress = row.progress or {}
        local said = {
            string.format("Scanning now: page %d%s, %s listings read, %s new so far; %s.", progress.page or ((record.pages or 0) + 1),
                progress.ofPages and string.format(" of about %d", progress.ofPages) or "", QueryUtils.Number(progress.read or record.n or 0),
                QueryUtils.Number(progress.fresh or 0), progress.resumed and "a whole scan, taken up where it stopped"
                or progress.topUp and "a whole scan; stopped early, the listings it read update the scan kept" or "a whole scan"),
            string.format("%s so far%s", ScanUtils.Size(record), row.where and (" in " .. row.where) or ""),
            last == "never" and "Never scanned before."
                or string.format(before and "Last scanned %s: that scan stands until this one ends." or "Last scanned %s.", last),
            "",
            row.live.words or "",
        }
        if row.standWords or weeksBefore then
            said[#said + 1] = ""
        end
        said[#said + 1] = row.standWords
        said[#said + 1] = weeksBefore
        return table.concat(said, "\n")
    end
    local topped = ScanUtils.TopUpText(record, now)
    local lines = {
        string.format("Scanned %s%s%s", QueryUtils.Ago(now - (record.at or now)), row.where and (" in " .. row.where) or "",
            topped ~= "" and ("; new listings added " .. QueryUtils.Ago(math.max(0, now - record.topAt))) or ""),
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
    if topped ~= "" then
        -- (What a top-up cannot know: the pages it did not read, so nothing is found gone by it.)
        lines[#lines + 1] = string.format("A scan stopped early %s added the listings it read that this scan lacked. What has gone since %s waits for a scan of the whole store.",
            QueryUtils.Ago(math.max(0, now - record.topAt)), QueryUtils.Ago(now - (record.at or now)))
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "View Listings shows what the scan holds."
    -- Where its trader stands this trader week, where that is on record (Scan.Rows' `standWords`, Place.StandWords; gsl-scansview,
    -- James, 2026-12-08: "if I hover it, maybe the tooltip can say where it currently is if we know"). The row's own place
    -- above (`where`, Smart Trader's answer as the Scans were read) stands as it was.
    if row.standWords then
        lines[#lines + 1] = row.standWords
    end
    if weeksBefore then
        lines[#lines + 1] = weeksBefore
    end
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
---@return string "12,340 listing(s) on 124 page(s), 3 h ago" and ", stopped early" where it did not reach the last page, and
---", new listings 2 min ago" where it was topped up since (ScanUtils.TopUpText)
function ScanUtils.Summary(record, now)
    return string.format("%s, %s%s%s", ScanUtils.Size(record), QueryUtils.Ago(now - (record.at or now)), record.done and "" or ", stopped early", ScanUtils.TopUpText(record, now))
end

---What a scan's end tells the player after the outcome: what is kept.
---@param new GuildSalesLedgerTrader the scan just ended
---@param old GuildSalesLedgerTrader|nil the scan kept for the trader until now
---@param kept boolean ScanUtils.Keeps' answer
---@param now integer
---@param topUp boolean|nil what it read that the scan kept lacks is added to that one (ScanActions' top-up)
---@return string
function ScanUtils.KeptText(new, old, kept, now, topUp)
    if (new.n or 0) <= 0 then
        return "nothing was read"
    end
    if kept then
        return ScanUtils.Size(new) .. " kept"
    end
    return string.format("%s read; the scan of %s with %s is kept%s", ScanUtils.Size(new), QueryUtils.Ago(now - (old.at or now)), ScanUtils.Size(old),
        topUp and ", and the listings read that it lacks are added to it" or "")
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
        left = secondsLeft >= 90 and (", about " .. QueryUtils.Left(secondsLeft))
            or secondsLeft >= 10 and string.format(", about %ds left", math.floor(secondsLeft / 10 + 0.5) * 10) or ", nearly done"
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

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("ScanUtils")
end
