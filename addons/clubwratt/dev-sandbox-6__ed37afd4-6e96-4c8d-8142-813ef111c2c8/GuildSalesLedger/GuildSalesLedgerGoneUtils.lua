-- GuildSalesLedgerGoneUtils.lua: what a scan of a trader no longer finds of the scan before it (pure).
--
-- A listing runs 30 days. One that an earlier scan held, that a later whole scan of the same
-- store does not hold, and that had time left to run when the later scan was made, was bought or
-- taken down in between: the game says which to nobody but the guild's members. That it went, and
-- what it asked, is the evidence the ledger keeps of the stores whose history it cannot read.
--
-- A listing whose time ran out between the two scans is not kept: it may have sold or run out,
-- and nothing tells the two apart (the user, 2026-12-05). It is counted, so a comparison says how
-- much of the store it could not judge.
--
-- What is kept is the evidence, one record a listing, not a figure worked out of it:
--   "id:subtype:level:instance,stack,price,gone,kind,window,left;"
--     the item's key as the link gives it (a set piece's every trait apart), the stack, the gold
--     asked for the stack, when the scan that missed it ended (seconds since StoreUtils.EPOCH),
--     what was seen of its going (KIND), the hours between the two scans (it went somewhere in
--     them) and the hours it still had to run.
-- A record stands by itself: it names its item by key, not by a place in a list, so it reads the
-- same years on and on another player's console, and no list has to be kept in step with it. A
-- figure (what an item goes for, how fast) is worked out from the records when it is asked for,
-- with whatever weights are then thought right; a figure kept in their place could not be worked
-- out again. Records are held as blocks of text, as sales are (StoreUtils.Pack).
--
-- A comparison is kept too, one line a rescan, so a rate has what it is a rate of:
--   "gone,window,before,stayed,went,lapsed,new,flags"
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local QueryUtils = GSL.QueryUtils

local GoneUtils = {}

-- The form the records are kept in. A reader of a later form reads this one too.
GoneUtils.VERSION = 1

-- What was seen of a listing's going. It is what was seen, not a verdict: how much each counts
-- toward "sold" is the reader's to weigh.
--   1  the player bought it (known, from the purchase itself)
--   2  gone, with no cheaper listing of the item left standing in that store
--   3  gone, while a cheaper listing of the item stayed (a buyer takes the cheapest first)
--   4  gone, and its seller has the item up in a listing that is new (taken down and priced anew, or sold and stocked again)
--   5  both 3 and 4
--   6 to 9  as 2 to 5, found missing by a search of a part of the store (SearchActions), not by a
--           whole scan: the listing should have been among the search's results and was not
GoneUtils.KIND_BOUGHT = 1
local KIND_GONE = 2
local BIT_CHEAPER_STAYED = 1
local BIT_REPOSTED = 2
local BIT_SEARCH = 4

-- Two readings of one listing's end agree to within this: the game gives the time left, and the
-- end is worked out from the clock when the page was read.
GoneUtils.TOLERANCE_S = 3600
-- Where more listings agree in all but their end than agree in their end as well, the ends are
-- not to be gone by, and a listing is matched without them.
local TIMES_OFF_MIN = 20

-- Comparisons kept per trader, the newest last.
GoneUtils.MAX_COMPARISONS = 40
-- What the records may take of add-on memory in all; the oldest block goes first. A round of 36
-- stores turning over once in a listing's 30 days would be some 190,000 listings gone, about
-- 45 bytes each; this is half of that, to be set by what the first rounds measure.
GoneUtils.MAX_BYTES = 4 * 1024 * 1024

local FLAG_OLD_PARTIAL = 1  -- the earlier scan stopped early: "new" counts what it had not read as well
local FLAG_SEAM = 2         -- one of the scans was taken up again mid-store: a listing near the seam can be missed or held twice
local FLAG_TIMES_OFF = 4    -- listings were matched without their ends

---@param cheaperStayed boolean a cheaper listing of the item stayed in the store
---@param reposted boolean the seller has the item up in a listing that is new
---@param bySearch boolean|nil a search found it missing, not a whole scan
---@return integer kind
function GoneUtils.Kind(cheaperStayed, reposted, bySearch)
    return KIND_GONE + (cheaperStayed and BIT_CHEAPER_STAYED or 0) + (reposted and BIT_REPOSTED or 0) + (bySearch and BIT_SEARCH or 0)
end

---@param kind integer
---@return boolean bought the player bought it
---@return boolean cheaperStayed
---@return boolean reposted
---@return boolean bySearch
function GoneUtils.ReadKind(kind)
    if kind == GoneUtils.KIND_BOUGHT then
        return true, false, false, false
    end
    local bits = kind - KIND_GONE
    return false, bits % 2 == BIT_CHEAPER_STAYED, math.floor(bits / BIT_REPOSTED) % 2 == 1, bits >= BIT_SEARCH
end

---A listing that went, in a word, for a row among an item's sales.
---@param kind integer KIND
---@return string "gone", "you bought", "relisted"
function GoneUtils.Word(kind)
    local bought, _cheaperStayed, reposted = GoneUtils.ReadKind(kind)
    return bought and "you bought" or reposted and "relisted" or "gone"
end

---What is known of a listing that went, for the words beside its row.
---@param row table { gone: integer KIND, windowHours: integer, leftHours: integer }
---@param traderName string
---@return string
function GoneUtils.RowWords(row, traderName)
    local bought, cheaperStayed, reposted, bySearch = GoneUtils.ReadKind(row.gone)
    if bought then
        return string.format("You bought this listing at %s.", traderName)
    end
    local lines = {
        string.format("A listing at %s that %s no longer found, with %s left to run: sold or taken down. The game does not say which.", traderName,
            bySearch and "a search" or "the next scan", (row.leftHours or 0) >= 48 and string.format("%d days", math.floor(row.leftHours / 24)) or string.format("%d h", row.leftHours or 0)),
        string.format("It went within %d h (the time between the two looks).", math.max(1, row.windowHours or 0)),
    }
    if reposted then
        lines[#lines + 1] = "Its seller has the item up in a new listing: likely taken down and priced anew."
    end
    if cheaperStayed then
        lines[#lines + 1] = "A cheaper listing of the item stayed: a buyer takes the cheapest first."
    end
    lines[#lines + 1] = "Not counted in the Fair Price."
    return table.concat(lines, "\n")
end

---@param key string "id:subtype:level:instance"
---@param stack integer
---@param price integer gold for the stack
---@param goneAt integer seconds since 1970: when the scan that missed it ended (a purchase: when it was bought)
---@param kind integer
---@param windowHours integer hours between the two scans; 0 for a purchase
---@param leftHours integer hours the listing still had to run
---@return string
function GoneUtils.Encode(key, stack, price, goneAt, kind, windowHours, leftHours)
    return string.format("%s,%d,%d,%d,%d,%d,%d;", key, stack, price, goneAt - StoreUtils.EPOCH, kind, windowHours, leftHours)
end

---Whether a block holds a record of one of the keys: a plain search of its text, before it is
---taken apart. Taking every record of a full store apart to find one item's made 13.7 MB of
---strings and numbers a pass (found in review, 2026-12-05); this way 0.2 MB.
---@param block string
---@param keys table<string, boolean>
---@return boolean
function GoneUtils.Holds(block, keys)
    for key in pairs(keys) do
        -- (A key that ends another key is found too; Each tells them apart.)
        if string.find(block, key .. ",", 1, true) then
            return true
        end
    end
    return false
end

---Call `each(key, stack, price, goneAt, kind, windowHours, leftHours)` for every record of a block.
---@param block string
---@param each fun(key: string, stack: integer, price: integer, goneAt: integer, kind: integer, windowHours: integer, leftHours: integer)
function GoneUtils.Each(block, each)
    for key, stack, price, time, kind, window, left in string.gmatch(block, "([%-%d:]+),(%d+),(%d+),(%d+),(%d+),(%d+),(%d+);") do
        each(key, tonumber(stack), tonumber(price), tonumber(time) + StoreUtils.EPOCH, tonumber(kind), tonumber(window), tonumber(left))
    end
end

---@return table an empty record of what went at one trader
function GoneUtils.NewRecord(name)
    return { name = tostring(name or ""), blocks = {}, bn = {}, bo = {}, n = 0, cmp = {} }
end

---@param record any
---@return boolean it has the shape of a trader's record
function GoneUtils.Valid(record)
    return type(record) == "table" and type(record.blocks) == "table" and type(record.bn) == "table" and type(record.bo) == "table" and type(record.cmp) == "table"
end

---Every record of a trader as a table (tests, and readers that want them all at once).
---@param record table
---@return table[] { key, stack, price, goneAt, kind, windowHours, leftHours }
function GoneUtils.List(record)
    local list = {}
    for _, block in ipairs(record.blocks) do
        GoneUtils.Each(block, function(key, stack, price, goneAt, kind, windowHours, leftHours)
            list[#list + 1] = { key = key, stack = stack, price = price, goneAt = goneAt, kind = kind, windowHours = windowHours, leftHours = leftHours }
        end)
    end
    return list
end

---The same listing in the later scan, not yet matched: of that stack, price and seller.
---@param list number[]|nil the later scan's listings of the item: stack, price, seller, end, four a listing (the end negative once matched)
---@param stack integer
---@param price integer
---@param seller integer the seller's place in the later scan's seller list; 0: none named; -1: not in that scan
---@return integer|nil same where such a listing begins in the list
---@return boolean reposted the seller has some listing of the item there that is not matched
local function Unmatched(list, stack, price, seller)
    local same, reposted = nil, false
    if list and seller >= 0 then
        for at = 1, #list, 4 do
            if list[at + 3] > 0 and list[at + 2] == seller then
                reposted = seller > 0
                if not same and list[at] == stack and list[at + 1] == price then
                    same = at
                end
            end
        end
    end
    return same, reposted
end

---Compare two scans of one store: what the later no longer holds of the earlier.
---The later scan has to be the whole store: of one stopped early nothing can be said to be gone.
---The earlier may have stopped early: what it did read and the later lacks is gone all the same.
---@param old GuildSalesLedgerTrader the earlier scan
---@param new GuildSalesLedgerTrader the later scan, a whole store
---@return table|nil result { records: string[], times: integer[], at, windowHours, before, stayed, went, lapsed, new, flags, drift }; nil where the two cannot be compared
function GoneUtils.Compare(old, new)
    if not new.done or (old.at or 0) <= 0 or (new.at or 0) <= old.at then
        return nil
    end
    local EachSale, KeyOfItem = StoreUtils.EachSale, StoreUtils.KeyOfItem
    local tolerance, goneAt = GoneUtils.TOLERANCE_S, new.at

    -- The later scan's listings by item key, as flat lists of numbers: a table a listing would
    -- cost ten times the memory for the seconds this runs.
    local newKeys, byKey = {}, {}
    for _, block in ipairs(new.blocks) do
        EachSale(block, function(item, stack, price, ending, seller)
            local key = newKeys[item]
            if key == nil then
                key = KeyOfItem(new.items[item] or "") or false
                newKeys[item] = key
            end
            if key then
                local list = byKey[key]
                if not list then
                    list = {}
                    byKey[key] = list
                end
                local n = #list
                list[n + 1], list[n + 2], list[n + 3], list[n + 4] = stack, price, seller, ending
            end
        end)
    end
    local sellerPlace = {}
    for place, name in ipairs(new.sellers) do
        sellerPlace[name] = place
    end

    -- First pass: every earlier listing finds itself in the later scan (same item, stack, price,
    -- seller and end), has run out, or is left over.
    local oldKeys, sellerMap = {}, {}
    local left = {}             -- the leftovers: key, stack, price, end, seller (the later scan's place), five a listing
    local cheapest = {}         -- key -> the lowest price for one among the listings that stayed
    local before, stayed, lapsed, drift = 0, 0, 0, 0
    for _, block in ipairs(old.blocks) do
        EachSale(block, function(item, stack, price, ending, seller)
            local key = oldKeys[item]
            if key == nil then
                key = KeyOfItem(old.items[item] or "") or false
                oldKeys[item] = key
            end
            if not key or stack < 1 then
                return
            end
            before = before + 1
            local sellerNew = 0
            if seller > 0 then
                sellerNew = sellerMap[seller]
                if not sellerNew then
                    sellerNew = sellerPlace[old.sellers[seller] or ""] or -1
                    sellerMap[seller] = sellerNew
                end
            end
            local list = byKey[key]
            local best, bestApart = nil, nil
            if list and sellerNew >= 0 then
                for at = 1, #list, 4 do
                    local other = list[at + 3]
                    if other > 0 and list[at] == stack and list[at + 1] == price and list[at + 2] == sellerNew then
                        local apart = math.abs(other - ending)
                        if apart <= tolerance and (not bestApart or apart < bestApart) then
                            best, bestApart = at, apart
                        end
                    end
                end
            end
            if best then
                list[best + 3] = -list[best + 3]
                stayed = stayed + 1
                if bestApart > drift then
                    drift = bestApart
                end
                local forOne = price / stack
                if not cheapest[key] or forOne < cheapest[key] then
                    cheapest[key] = forOne
                end
            elseif ending <= goneAt + tolerance then
                lapsed = lapsed + 1
            else
                local n = #left
                left[n + 1], left[n + 2], left[n + 3], left[n + 4], left[n + 5] = key, stack, price, ending, sellerNew
            end
        end)
    end

    -- Are the ends to be gone by? Where the leftovers mostly have their like in the later scan
    -- with another end, they are not (the game's time left is coarser than thought, or the clock
    -- was set): such a pair is then one listing, not one gone and one new.
    local apartCount = 0
    for at = 1, #left, 5 do
        if Unmatched(byKey[left[at]], left[at + 1], left[at + 2], left[at + 4]) then
            apartCount = apartCount + 1
        end
    end
    local timesOff = apartCount >= TIMES_OFF_MIN and apartCount > stayed

    -- Second pass: a leftover is gone, and what was seen of its going is its kind.
    local records, times, went = {}, {}, 0
    local windowHours = math.max(1, math.ceil((goneAt - old.at) / 3600))
    for at = 1, #left, 5 do
        local key, stack, price, ending, sellerNew = left[at], left[at + 1], left[at + 2], left[at + 3], left[at + 4]
        local list = byKey[key]
        local same, reposted = Unmatched(list, stack, price, sellerNew)
        if timesOff and same then
            list[same + 3] = -list[same + 3]
            stayed = stayed + 1
            local forOne = price / stack
            if not cheapest[key] or forOne < cheapest[key] then
                cheapest[key] = forOne
            end
        else
            went = went + 1
            local cheaperStayed = cheapest[key] ~= nil and cheapest[key] < price / stack
            records[went] = GoneUtils.Encode(key, stack, price, goneAt, GoneUtils.Kind(cheaperStayed, reposted), windowHours, math.max(0, math.floor((ending - goneAt) / 3600)))
            times[went] = goneAt
        end
    end

    local new_ = 0
    for _, list in pairs(byKey) do
        for at = 4, #list, 4 do
            if list[at] > 0 then
                new_ = new_ + 1
            end
        end
    end
    local flags = (old.done and 0 or FLAG_OLD_PARTIAL) + (((old.seams or 0) + (new.seams or 0)) > 0 and FLAG_SEAM or 0) + (timesOff and FLAG_TIMES_OFF or 0)
    return { records = records, times = times, at = goneAt, windowHours = windowHours, before = before, stayed = stayed, went = went, lapsed = lapsed, new = new_, flags = flags,
        oldPartial = not old.done, timesOff = timesOff, drift = drift, apart = apartCount }
end

---@param result table GoneUtils.Compare's, or a comparison read back
---@return string a comparison as it is kept
function GoneUtils.ComparisonText(result)
    return string.format("%d,%d,%d,%d,%d,%d,%d,%d", result.at - StoreUtils.EPOCH, result.windowHours, result.before, result.stayed, result.went, result.lapsed, result.new, result.flags)
end

---@param text any a comparison as it is kept
---@return table|nil { at, windowHours, before, stayed, went, lapsed, new, flags, oldPartial, seam, timesOff }
function GoneUtils.ReadComparison(text)
    if type(text) ~= "string" then
        return nil
    end
    local at, window, before, stayed, went, lapsed, new_, flags = string.match(text, "^(%d+),(%d+),(%d+),(%d+),(%d+),(%d+),(%d+),(%d+)$")
    if not at then
        return nil
    end
    flags = tonumber(flags)
    return { at = tonumber(at) + StoreUtils.EPOCH, windowHours = tonumber(window), before = tonumber(before), stayed = tonumber(stayed), went = tonumber(went), lapsed = tonumber(lapsed),
        new = tonumber(new_), flags = flags, oldPartial = flags % 2 >= 1, seam = flags % 4 >= 2, timesOff = flags % 8 >= 4 }
end

---@param hours integer
---@return string "5 h", "3 d"
local function Span(hours)
    if hours < 48 then
        return string.format("%d h", hours)
    end
    return string.format("%d d", math.floor(hours / 24 + 0.5))
end

---A comparison in words, for the scan's end and the scans' table.
---@param comparison table GoneUtils.Compare's or ReadComparison's
---@return string "Against the scan 3 d before: 4,100 listing(s) still there, 412 gone with time left (sold or taken down), 150 run out, 510 new."
function GoneUtils.Sentence(comparison)
    local Number = QueryUtils.Number
    local text = string.format("Against the scan %s before: %s listing(s) still there, %s gone with time left (sold or taken down), %s run out", Span(comparison.windowHours),
        Number(comparison.stayed), Number(comparison.went), Number(comparison.lapsed))
    -- An earlier scan that stopped early had not read the whole store: what is new to it is not new to the store.
    if not comparison.oldPartial then
        text = text .. string.format(", %s new", Number(comparison.new))
    end
    return text .. "."
end

---The blocks to drop so that what is kept fits: the oldest first, whichever trader's.
---@param records table<integer, table> the traders' records
---@param maxBytes integer
---@return table[] { guildId, block: integer } in the order to drop them; a block's number is its place before any is dropped
function GoneUtils.Overflow(records, maxBytes)
    local bytes, blocks = 0, {}
    for guildId, record in pairs(records) do
        for index, block in ipairs(record.blocks) do
            bytes = bytes + #block + 32
            blocks[#blocks + 1] = { guildId = guildId, block = index, newest = record.bn[index] or 0, bytes = #block + 32 }
        end
    end
    if bytes <= maxBytes then
        return {}
    end
    table.sort(blocks, function(a, b)
        if a.newest ~= b.newest then
            return a.newest < b.newest
        end
        if a.guildId ~= b.guildId then
            return a.guildId < b.guildId
        end
        return a.block < b.block
    end)
    local drop = {}
    for _, entry in ipairs(blocks) do
        if bytes <= maxBytes then
            break
        end
        bytes = bytes - entry.bytes
        drop[#drop + 1] = entry
    end
    return drop
end

GSL.GoneUtils = GoneUtils
