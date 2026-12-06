-- GuildSalesLedgerFinderActions.lua: the trader scans read for the ledger's screen.
--
-- Two readings, each a job on the ledger's queue (QueryActions), a few milliseconds a frame:
--   Finder.Deals     every scan kept, read for the listings that would leave gold;
--   Finder.Listings  the scans, or one, read for the listings of a name, best by an order.
-- Neither sends anything to a trader: a scan is what Scan Trader read, as old as its end.
--
-- Deals in two steps (FinderUtils). First every listing is estimated from text alone: the
-- item's key and quality from the scan, the guilds' average from the ledger's totals, TSC Price
-- Fetcher's average from its table by item id. No item is asked about, so a store of 8,000
-- items costs none of the add-on memory a first look at an item takes for good. Then the best
-- few hundred by that estimate are judged the way a trader's search results are (the item's
-- link built from its key, the same averages, the same margin), and only those the judging
-- confirms are rows. A set piece is why the second step is needed at all: a scan keeps each
-- trait of it as an item of its own, and which of them are pieces only the game can say.
--
-- A reading's rows are kept (Finder.Keep, Finder.Held) and handed out again for as long as what
-- they were read from stands: the scans (Scan.Listen says when one begins, ends or is dropped)
-- and, for deals, the averages (Query.Revision) and the Deal from setting. A sale coming into the
-- ledger moves an average a little: rows judged by the averages stand for an hour after one
-- (JUDGED_FRESH_S), since sales come every few minutes. Opening Deals a
-- second time, or stepping to it and back, reads nothing. A listing bought leaves the rows kept
-- (the scans say which), so a purchase costs no reading either; a listing whose time has run out
-- is left out when the rows are handed out. Held in memory only: the first opening after a UI
-- load reads.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local Store = GSL.Store
local QueryUtils = GSL.QueryUtils
local Query = GSL.Query
local DealsUtils = GSL.DealsUtils
local Deals = GSL.Deals
local ScanUtils = GSL.ScanUtils
local Scan = GSL.Scan
local MarketUtils = GSL.MarketUtils
local FinderUtils = GSL.FinderUtils

local Finder = {}

-- At most so many a frame, whatever the clock says; the frame's share of time (QueryActions:
-- 4 ms, 12 while the screen waits on a reading) ends a step well before, as a rule.
local BLOCKS_PER_FRAME = 80
local JUDGED_PER_FRAME = 75
local CATEGORIES_KEPT = 5000        -- item ids whose category is kept for the UI load
-- A set piece's key in the ledger ends so (StoreUtils.PieceKey): how the ledger's pieces are found by name.
local PIECE_SUFFIX = ":364:50:0;"
local NAME_PATTERN = "^[^;]*;%d+;(.*)$"   -- an item text's name
-- A set piece is gear, and gear's key has a level: only such an item is looked up by name.
local MIN_GEAR_LEVEL = 2
-- What a seller keeps of a price: the listing fee and the trader's cut are the same at every trader.
local KEEP_SHARE = DealsUtils.DEFAULT_KEEP_SHARE

local categoryOf, categoriesKept = {}, 0
-- Item ids the judging found to be gear that goes for its own quality (Item.OwnQuality), kept for
-- the UI load: their estimate is TSC's average of the quality alone, as their judging is. Until
-- an item is judged once the estimate cannot know (only the game can say), and takes the higher
-- average; so a reading whose best few hundred were crowded by such gear reads again.
local ownQuality, ownQualityKept = {}, 0
local OWN_QUALITY_KEPT = 5000
-- Names two or more items of the scans share (FinderUtils.GearName), and what the game said of
-- them: true where it is gear and no companion's, so every kind of it is one item of the index;
-- false where each is its own (a glyph in two qualities). Kept for the UI load: the game is
-- asked once a name.
local gearNames, gearNamesKept = {}, 0
local gearNamesUnasked = {}     -- the names among them not asked about for want of room: each its own for the UI load
local GEAR_NAMES_KEPT = 10000
local GEAR_ASK_ROOM_MB = 1      -- the add-on pool's room left before a building's stop under which no name is asked about
local MAX_ROUNDS = 3
local byItemType, byFilterType = nil, nil

-- The readings kept: { kind, signature, rows, summary, at, uses }, the newest last.
local kept = {}
-- One record an item over every scan kept (see "the index" below); nil until built. A scan that
-- ends has it put right for the items of the scans that left and came (QueueUpdate); it is let
-- go when the scans are forgotten, the deals' rule or the averages change, or it grows old.
local index = nil
-- The index's putting right where one is queued or under way: { held, guildId, data, touched, step, restart, tell }.
local pendingUpdate = nil
-- An index was let go since the last collection: the next building collects first. The console's
-- collector leaves what was let go standing for minutes, and a building on top of it is twice
-- the memory (80.7 to 88.7 MB and no table, 72.5 after one collection: the user's logs, 2026-12-05).
local collectDue = false
-- The index's building where one is under way: { step, signature, onProgress }. It is the
-- module's, not the job's that began it: a word typed or a tick set while it runs drops that job
-- and begins another (the table's Read), and the new one carries the same building on. Before
-- 0.21.0 it began the reading of every scan again, so typing during the loading seemed to do
-- nothing and cost the building's memory twice (the user, 2026-12-05: "while the page was being
-- loaded ... and I typed something out, it didn't seem to respect what I typed").
local building = nil
-- How many of a kind: a market reading is one price band's (some hundreds of rows, each with a
-- figure per trader), a listings reading one search's.
local KEEP = { deals = 1, market = 2, listings = 2 }
-- However little changed, a reading is not handed out for longer than this: listings run out,
-- and a market row's counts cannot be put right without reading.
local KEPT_MAX_AGE_S = 6 * 3600
-- Rows judged by the averages (the deals, one item's listings), once a sale has come into the
-- ledger since they were read: handed out for this long, then read anew.
local JUDGED_FRESH_S = 3600

---@return integer[] the traders with a scan kept, the newest scan first
function Finder.TraderIds()
    return Scan.GuildIds()
end

---@param traderId integer
---@return table|nil record the scan kept of a trader; of one never scanned whole, the scan under way where it has passed a deal (Scan.Live): its name and its place
local function RecordOf(traderId)
    local record = Scan.Record(traderId)
    if not record then
        local live = Scan.Live()
        record = live and live.guildId == traderId and live.record or nil
    end
    return record
end

---@param traderId integer
---@return string
function Finder.TraderName(traderId)
    local record = RecordOf(traderId)
    return record and ScanUtils.Name(record, traderId) or ("Guild " .. tostring(traderId))
end

---What a list is read from.
---@param traderId integer|nil one trader, or nil for every scan
---@return integer scans
---@return integer listings
---@return integer newest when the newest of them ended
---@return integer oldest when the oldest did
function Finder.Summary(traderId)
    local scans, listings, newest, oldest = 0, 0, 0, 0
    for _, guildId in ipairs(Scan.GuildIds()) do
        if not traderId or guildId == traderId then
            local record = Scan.Record(guildId)
            scans, listings = scans + 1, listings + record.n
            if record.at > newest then
                newest = record.at
            end
            if oldest == 0 or record.at < oldest then
                oldest = record.at
            end
        end
    end
    return scans, listings, newest, oldest
end

---@param traderId integer
---@return string the trader as a list names it: "Mournhold - Kiosk Kings", the place being where its store was scanned
function Finder.TraderLabel(traderId)
    local record = RecordOf(traderId)
    return ScanUtils.Label(Finder.TraderName(traderId), record and record.where or nil)
end

---@param traderId integer
---@return string the trader as a tooltip's line: "Mournhold: Kiosk Kings" (ScanUtils.PlaceLine)
function Finder.TraderPlace(traderId)
    local record = RecordOf(traderId)
    return ScanUtils.PlaceLine(Finder.TraderName(traderId), record and record.where or nil)
end

---@param traderId integer
---@return string|nil where the trader's store was scanned: "Mournhold, Deshaan"
function Finder.TraderWhere(traderId)
    local record = Scan.Record(traderId)
    return record and record.where or nil
end

-- ---------------------------------------------------------------- readings kept

---@param kind string "deals", "market" or "listings"
---@param spec table what the reading was asked for
---@return string what tells one reading of a kind from another; for deals, what its rows hang on beside the scans
local function SignatureOf(kind, spec)
    if kind == "deals" then
        return string.format("%d/%d/%d/%d/%d", spec.threshold, spec.quick or spec.threshold, spec.fastSales or 0, spec.minTier or 0, Query.Revision())
    elseif kind == "market" then
        return string.format("%s/%s", tostring(spec.lo), tostring(spec.hi))
    end
    if spec.key then
        -- One item's listings are set against its averages and the deals' rule: kept while those stand.
        local rule = Deals.Rule()
        return string.format("item/%s/%s/%d/%d/%d/%d/%d/%d", spec.key, spec.gear or "", spec.limit or 0, rule.threshold, rule.quick, rule.fastSales, rule.minTier, Query.Revision())
    end
    return string.format("%s/%s/%s/%d", tostring(spec.traderId), spec.words and table.concat(spec.words, " ") or "", tostring(spec.sort), spec.limit or 0)
end

---Keep a reading's rows for the next asking.
---@param kind string
---@param spec table
---@param rows table[]
---@param summary table
function Finder.Keep(kind, spec, rows, summary)
    local signature = SignatureOf(kind, spec)
    local ofKind = 0
    for index = #kept, 1, -1 do
        local entry = kept[index]
        if entry.kind == kind then
            -- The same reading again takes the place of the one kept; beyond what a kind may keep, the oldest go.
            if entry.signature == signature then
                table.remove(kept, index)
            else
                ofKind = ofKind + 1
                if ofKind >= KEEP[kind] then
                    table.remove(kept, index)
                end
            end
        end
    end
    -- A list of its own: the one handed to the screen is the screen's to cut and order.
    local own = {}
    for index, row in ipairs(rows) do
        own[index] = row
    end
    kept[#kept + 1] = { kind = kind, signature = signature, rows = own, summary = summary, at = GetTimeStamp(), uses = 0,
        judged = kind == "deals" or spec.key ~= nil, sales = Query.SalesAdded() }
end

---The rows of a reading kept, where what it was read from still stands.
---@param kind string
---@param spec table
---@return table[]|nil rows a list of its own: the rows kept, less the listings whose time has run out
---@return table|nil summary
---@return integer|nil age seconds since the reading
function Finder.Held(kind, spec)
    local signature = SignatureOf(kind, spec)
    local now = GetTimeStamp()
    for index = #kept, 1, -1 do
        local entry = kept[index]
        if now - entry.at > KEPT_MAX_AGE_S or (entry.judged and entry.sales ~= Query.SalesAdded() and now - entry.at > JUDGED_FRESH_S) then
            table.remove(kept, index)
        elseif entry.kind == kind and entry.signature == signature then
            local rows = {}
            for _, row in ipairs(entry.rows) do
                if not row.expiry or row.expiry > now then
                    rows[#rows + 1] = row
                end
            end
            entry.uses = entry.uses + 1
            GSL.Count("readingsReused")
            GSL.Log("finder: %s: %d row(s) of the reading %d s ago, kept (asked for %d time(s) since); nothing read", kind, #rows, now - entry.at, entry.uses)
            return rows, entry.summary, now - entry.at
        end
    end
    return nil, nil, nil
end

---@return integer readings kept
function Finder.KeptCount()
    return #kept
end

-- What the last scan's end said of its store's deals: { text, at }.
local scanDeals = nil

---A scan of a whole store has ended: say what deals that store holds (the Deals after a scan setting).
---@param data table { guildId, name, kept, done }
local function TellScanDeals(data)
    if GSL.state.savedVars.dealAlert ~= true or not (data.kept and data.done) then
        return
    end
    local spec = Deals.Rule()
    spec.traderId = data.guildId
    Finder.Deals(spec, nil, GSL.Guard("ScanDeals", function(rows)
        local text = FinderUtils.ScanDealsText(data.name, rows)
        GSL.Log("scan deals at %s (%d): %s", tostring(data.name), data.guildId, text or "none")
        scanDeals = { text = text or (tostring(data.name) .. ": no deals."), at = GetTimeStamp() }
        if text and rawget(_G, "ZO_Alert") and rawget(_G, "UI_ALERT_CATEGORY_ALERT") then
            ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, "Guild Sales Ledger: " .. text)
        end
    end))
end

---@param now integer
---@return string|nil what the last scan's end said of its store's deals, for the Status row
function Finder.LastScanDeals(now)
    if not scanDeals then
        return nil
    end
    return string.format("Deals at the last store scanned, %s: %s", QueryUtils.Ago(now - scanDeals.at), scanDeals.text)
end

local QueueUpdate, IndexHeld    -- below, with the index

---The index and a building of it are let go; the next building collects first.
local function DropIndex()
    if index or building then
        collectDue = true
    end
    index, building, pendingUpdate = nil, nil, nil
end

---One listing more or less of an item of the index, outside a scan: its lowest price, its oldest
---listing and its traders stand as they were until the index is next put right, which takes the
---item in (`adjusted`). A putting right under way begins again: it may have read the listing or not.
---@param held table the index
---@param item integer
local function Adjusted(held, item)
    held.adjusted = held.adjusted or {}
    held.adjusted[item] = true
    if pendingUpdate and pendingUpdate.held == held then
        pendingUpdate.restart = true
    end
end

-- The rank of each level code met (FinderUtils.LevelCode): a few dozen codes stand for every
-- level and quality, so the game is asked a few dozen times a UI load, whatever the scans hold.
local levelRanks = {}

---@param itemText string
---@return integer rank FinderUtils.Rank; 0 where the game does not say
local function RankOf(itemText)
    local code = FinderUtils.LevelCode(itemText)
    if not code then
        return 0
    end
    local rank = levelRanks[code]
    if rank == nil then
        local link = StoreUtils.LinkOfKey(StoreUtils.KeyOfItem(itemText) or "")
        local askLevel, askChampion = rawget(_G, "GetItemLinkRequiredLevel"), rawget(_G, "GetItemLinkRequiredChampionPoints")
        local okLevel, level = pcall(function() return link and type(askLevel) == "function" and askLevel(link) or 0 end)
        local okChampion, champion = pcall(function() return link and type(askChampion) == "function" and askChampion(link) or 0 end)
        rank = FinderUtils.Rank(okLevel and level or 0, okChampion and champion or 0)
        levelRanks[code] = rank
        GSL.Count("levelCodesAsked")
    end
    return rank
end
Finder.RankOf = RankOf

---Gear of a name is one item whatever its level (0.30.0; the user, 2026-12-06: "the CP level of
---gear should be part of the same listing. If we've seen gear of differing CP levels, they should
---all be part of the same stack"). From 0.27.0 each level was an item of its own. The row shows
---the kind its cheapest listing is of, its level after its name where that is under the highest.
---@param itemText string
---@return string|nil key the gear's key in the index (its name, of any level), nil where the text cannot be gear's
---@return string|nil name
local function GearKeyOf(itemText)
    local name = FinderUtils.GearName(itemText)
    if not name then
        return nil, nil
    end
    return FinderUtils.GearKey(name, FinderUtils.ANY_RANK), name
end

-- Gear of a name is one item whatever its level, but what it goes for is a level's: the index
-- keeps the lowest figure of the kinds of each level (rankEst, rankTsc: [item * RANK_SPAN + rank])
-- and an item's `est` is that of the level its cheapest listing is of, the one its row shows
-- (found in review, 2026-12-06: with one figure a name, a Level 20 piece listed at 500 read as
-- going for the CP 160 pieces' 20,000, a deal with a profit of 17,900).
local RANK_SPAN = 2048      -- over every rank (FinderUtils.Rank: a level to 50, or 1000 and the champion points)

---What an item of the index goes for at the level of one kind of it.
---@param held table the index
---@param item integer
---@param itemText string the kind (or its key alone)
---@return number|nil nil where gear of that level has no figure
---@return boolean own the level is the one the item's row shows (or the item is not gear of several kinds)
local function GoesAt(held, item, itemText)
    local goes = held.est[item] or nil
    if not held.kinds[item] then
        return goes, true
    end
    local rank = RankOf(itemText)
    if rank == RankOf(held.text[item]) then
        return goes, true
    end
    return held.rankEst and held.rankEst[item * RANK_SPAN + rank] or nil, false
end

---An item's counts and its lowest price cannot be put right in a reading kept without reading:
---a Market reading that holds the item goes, any other stays.
---@param key string|nil the item's key; nil: every Market reading (a row of gear goes by its cheapest kind's key, not by each kind's)
local function ForgetReadingsOf(key)
    for position = #kept, 1, -1 do
        local entry = kept[position]
        if entry.kind == "market" then
            local holds = key == nil
            for _, row in ipairs(holds and {} or entry.rows) do
                if row.key == key then
                    holds = true
                    break
                end
            end
            if holds then
                table.remove(kept, position)
            end
        end
    end
end

---The scans changed: what was read from them is let go or put right. A listing bought: it leaves the rows kept.
---@param event string Scan.Listen's
---@param data table|nil
local function OnScans(event, data)
    if event == "page" or event == "begun" then
        return      -- a scan under way began or took a page in: nothing kept has changed
    end
    if event == "added" then
        -- A search found a listing a scan lacked: one more of the item in the index, and its
        -- lowest price where it is the cheapest. What the item goes for, whether the listing
        -- is a deal, and an item the index has not met wait for the index to be put right,
        -- which the Market's next reading does first (`left`; found in review, 2026-12-06: a
        -- listing added can change what the item goes for, and nothing read it until a scan
        -- ended).
        local held, record = index, data and Scan.Record(data.guildId)
        if data and data.own then
            -- The player's own: no listing of the index's, as a building leaves them out (the
            -- user, 2026-12-06: "We shouldnt be counting our own listings when it comes to last
            -- seen"; until 0.30.0 one a search added was counted, and could be an item's lowest
            -- price, its place and its Seen, until the index was put right). The readings of
            -- listings kept have it as a row, so they go.
            ForgetReadingsOf(nil)
            return
        end
        if held then
            held.left = true
            ForgetReadingsOf(nil)
        end
        local item = held and record and held.byText[record.items[data.item] or ""]
        local itemText = record and record.items[data.item] or ""
        if held and not item then
            -- A kind the index has not met may be gear of a name it has (FinderUtils.GearName):
            -- that item is the one to put right, or the new kind's listing would be left out of
            -- it (found in review, 2026-12-05). Known gear takes the listing in at once.
            local gearKey = GearKeyOf(itemText)
            local named = gearKey and held.byName[gearKey] or nil
            if named and held.kinds[named] then
                held.byText[itemText], item = named, named
            elseif named then
                Adjusted(held, named)
            end
        end
        if item then
            held.count[item], held.units[item], held.total[item] = held.count[item] + 1, held.units[item] + data.stack, held.total[item] + data.price
            local each = data.price / math.max(1, data.stack)
            if not held.lo[item] or each < held.lo[item] then
                -- The cheapest of the item now (and of an item no scan listed any more, whose
                -- tooltip said "One: 0"): its lowest price is this, here. A reading kept that
                -- holds the item has the old one.
                held.lo[item], held.loAt[item] = each, data.guildId
                held.loStack[item] = data.stack
            end
            Adjusted(held, item)
        elseif pendingUpdate then
            pendingUpdate.restart = true    -- an item the index has not met: the putting right meets it
        end
        return
    end
    if event == "scanned" then
        if data then
            -- With the index held, the store's deals are read off it once it is put right; else the store's scan is read for them.
            if pendingUpdate and pendingUpdate.guildId == data.guildId then
                pendingUpdate.tell = data
            else
                TellScanDeals(data)
            end
        end
        return
    end
    if event == "replaced" and data then
        -- A scan ended and took its place among the scans kept. The readings kept are of the
        -- scans as they were; the index is put right for the items of the scans that left and
        -- came (before 0.24.0 it was let go, and built anew from every scan: 12 to 15 s, twice
        -- a scan with the Market up, the user's logs of 2026-12-05).
        local held = IndexHeld()
        if #kept > 0 then
            GSL.Log("finder: %d reading(s) kept let go: a scan ended", #kept)
        end
        kept = {}
        if held and not building and not pendingUpdate then
            QueueUpdate(held, data)
        elseif index or building then
            -- A building under way reads the scans as it goes, and a second scan ending on a
            -- putting right is rare: from the first listing again.
            GSL.Log("finder: the index let go: a scan ended while %s", building and "it was built" or "it was put right")
            DropIndex()
        end
        return
    end
    if (event ~= "bought" and event ~= "went") or not data then
        if #kept > 0 or index then
            GSL.Log("finder: %d reading(s) kept%s let go: the scans changed", #kept, index and " and the index" or "")
        end
        kept = {}
        DropIndex()
        return
    end
    -- The index: one listing less of the item; where it was the item's deal, that is gone. Its
    -- lowest price and oldest listing stand as they were until the index is put right.
    local held, record = index, Scan.Record(data.guildId)
    local item = held and record and held.byText[record.items[data.item] or ""]
    if item then
        held.count[item], held.units[item], held.total[item] = math.max(0, held.count[item] - 1), math.max(0, held.units[item] - data.stack), math.max(0, held.total[item] - data.price)
        local deal = held.deal[item]
        if deal and deal.trader == data.guildId and deal.item == data.item and deal.stack == data.stack and deal.price == data.price and deal.seller == data.seller then
            held.deal[item] = nil
            held.deals = math.max(0, (held.deals or 1) - 1)
        end
        if held.loAt[item] == data.guildId and held.lo[item] == data.price / math.max(1, data.stack) then
            -- It may have been the cheapest: where that is and when it was seen is not known
            -- until the index is put right (the tooltip leaves Seen and Location out).
            held.loAt[item] = nil
            held.loStack[item] = nil
        end
        Adjusted(held, item)
        -- With a listing gone, the item's lowest price, its traders and when it was last seen
        -- may be another's: the Market's next reading has the index put right first (the user,
        -- 2026-12-05: "I see some that say seen just now, but when I click on where it's
        -- listed, I'm not seeing the trader that's right in front of me that I just scanned").
        held.left = true
    end
    if item then
        ForgetReadingsOf(nil)   -- every Market reading kept: the next one has the index put right first
    else
        ForgetReadingsOf(data.key or "")
    end
    for index = #kept, 1, -1 do
        local entry = kept[index]
        if entry.kind ~= "market" then
            for at, row in ipairs(entry.rows) do
                if row.trader == data.guildId and row.item == data.item and row.stack == data.stack and row.price == data.price and row.seller == data.seller then
                    table.remove(entry.rows, at)
                    if entry.summary.total then
                        entry.summary.total = entry.summary.total - 1
                    end
                    break
                end
            end
        end
    end
end
Scan.Listen(OnScans)

---@param ids integer[]
---@return integer blocks the scans of those traders hold
local function TotalBlocks(ids)
    local blocks = 0
    for _, guildId in ipairs(ids) do
        local record = Scan.Record(guildId)
        blocks = blocks + (record and #record.blocks or 0)
    end
    return blocks
end

-- ---------------------------------------------------------------- an item's category

local function Constants()
    if byItemType then
        return
    end
    byItemType, byFilterType = {}, {}
    local function Map(target, name, category)
        local value = rawget(_G, name)
        if value ~= nil then
            target[value] = category
        end
    end
    Map(byItemType, "ITEMTYPE_FURNISHING", "furnishing")
    Map(byItemType, "ITEMTYPE_RECIPE", "recipe")
    Map(byItemType, "ITEMTYPE_RACIAL_STYLE_MOTIF", "motif")
    Map(byItemType, "ITEMTYPE_WEAPON", "gear")
    Map(byItemType, "ITEMTYPE_ARMOR", "gear")
    Map(byFilterType, "ITEMFILTERTYPE_FURNISHING", "furnishing")
    Map(byFilterType, "ITEMFILTERTYPE_WEAPONS", "gear")
    Map(byFilterType, "ITEMFILTERTYPE_ARMOR", "gear")
    Map(byFilterType, "ITEMFILTERTYPE_JEWELRY", "gear")
    Map(byFilterType, "ITEMFILTERTYPE_CRAFTING", "material")
    Map(byFilterType, "ITEMFILTERTYPE_CONSUMABLE", "consumable")
end

---Gear is one of two categories: a piece of a set of the game's set collections, or any other.
---@param category string
---@param itemLink string
---@return string
local function OfGear(category, itemLink)
    if category ~= "gear" then
        return category
    end
    -- The ledger's own answer, kept an item id (ItemActions: a piece of the game's set collections).
    local ok, piece = pcall(GSL.Item.IsPiece, itemLink)
    return ok and piece and "setgear" or "gear"
end

---@param itemLink string
---@return string a member of FinderUtils.CATEGORIES, never "all"
local function AskCategory(itemLink)
    Constants()
    -- A companion's gear is a market of its own: the game files it under armour, weapons and jewelry.
    if GSL.Item.IsCompanions(itemLink) then
        return "companion"
    end
    -- What goes into the craft bag is a market of its own: it stacks without end and takes no
    -- place in the inventory, whatever tab the game files it under.
    local virtual = rawget(_G, "CanItemLinkBeVirtual")
    if type(virtual) == "function" then
        local ok, can = pcall(virtual, itemLink)
        if ok and can == true then
            return "material"
        end
    end
    local getType, getFilters = rawget(_G, "GetItemLinkItemType"), rawget(_G, "GetItemLinkFilterTypeInfo")
    if type(getType) == "function" then
        local ok, itemType = pcall(getType, itemLink)
        if ok and byItemType[itemType] then
            return OfGear(byItemType[itemType], itemLink)
        end
    end
    if type(getFilters) == "function" then
        local filters = { pcall(getFilters, itemLink) }
        if filters[1] then
            -- The inventory's own tabs; an item can be under several, the first known one counts.
            for index = 2, #filters do
                if byFilterType[filters[index]] then
                    return OfGear(byFilterType[filters[index]], itemLink)
                end
            end
        end
    end
    return "other"
end

---What kind of thing an item is, asked of the game once per item id and UI load: a furnishing,
---a recipe or plan, a motif, gear, a material, a consumable, or something else.
---@param itemLink string
---@return string a member of FinderUtils.CATEGORIES, never "all"
function Finder.CategoryOf(itemLink)
    local _key, itemId = StoreUtils.KeyOfLink(itemLink)
    if not itemId then
        return "other"
    end
    local category = categoryOf[itemId]
    if not category then
        category = AskCategory(itemLink)
        if categoriesKept >= CATEGORIES_KEPT then
            categoryOf, categoriesKept = {}, 0
        end
        categoryOf[itemId] = category
        categoriesKept = categoriesKept + 1
    end
    return category
end

-- ---------------------------------------------------------------- estimates

local function Index(list, key)
    return list[key]
end

---@param itemId integer
---@return string|nil what TSC Price Fetcher's table holds for the item; nil where there is no table, it is still loading, or it has none
local function TscEntry(itemId)
    local api = rawget(_G, "TSCPriceDataAPI")
    local data = type(api) == "table" and api.priceData
    if type(data) ~= "table" then
        return nil
    end
    local ok, entry = pcall(Index, data, itemId)
    return ok and type(entry) == "string" and entry or nil
end

---A name's length and its first and last byte as one number: what tells most names apart
---without a string being made of them.
---@param text string
---@param from integer where the name begins in it
---@return integer
local function Signature(text, from)
    return (#text - from + 1) * 65536 + (string.byte(text, from) or 0) * 256 + (string.byte(text, #text) or 0)
end

---@return table<string, integer> the ledger's set pieces by name
---@return table<integer, boolean> those names' signatures
local function PieceNames()
    local names, signatures = {}, {}
    for position, text in ipairs(Store.Items()) do
        if string.find(text, PIECE_SUFFIX, 1, true) then
            local name = string.match(text, NAME_PATTERN)
            if name then
                names[name] = position
                signatures[Signature(name, 1)] = true
            end
        end
    end
    return names, signatures
end

---The ledger's set piece of an item text's name, where it has one. The name is made a string
---only where a piece of its length, first and last letter exists.
---@param text string an entry of a scan's item list, "key;quality;name"
---@param names table<string, integer>
---@param signatures table<integer, boolean>
---@return integer|nil position
local function PieceOfName(text, names, signatures)
    local first = string.find(text, ";", 1, true)
    local second = first and string.find(text, ";", first + 1, true)
    if not second or not signatures[Signature(text, second + 1)] then
        return nil
    end
    return names[string.sub(text, second + 1)]
end

---The guilds' average a listing may be judged against, without asking the game which. The judging
---goes by the place the item's key names, or by every place of its id where the id alone says
---what the item is (Query.Positions), which only the game can tell: so the higher of the two.
---@param totals GuildSalesLedgerTotals
---@param exact integer|nil the place the item's key names, or the ledger's piece of its name
---@param itemId integer
---@param piece boolean the place is a set piece's: a piece is never judged by its id
---@return number|nil average
---@return boolean certain the judging has that average or a lower one, whichever way it goes
local function GuildEstimate(totals, exact, itemId, piece)
    local byKey = nil
    if exact and (totals.count[exact] or 0) >= DealsUtils.MIN_GUILD_SALES then
        byKey = QueryUtils.Average(totals, exact)
    end
    local held = not piece and Store.HeldUnderId(itemId) or nil
    if held == nil or held == exact then
        return byKey, true
    end
    local count, units, gold = 0, 0, 0
    for _, position in ipairs(type(held) == "table" and held or { held }) do
        count = count + (totals.count[position] or 0)
        units = units + (totals.units[position] or 0)
        gold = gold + (totals.gold[position] or 0)
    end
    local byId = count >= DealsUtils.MIN_GUILD_SALES and units > 0 and gold / units or nil
    if byKey and byId then
        return math.max(byKey, byId), true
    end
    -- One way of judging has an average and the other has none: the listing may be judged against TSC's alone.
    return byKey or byId, false
end

---The guilds' sales of an item in the Days counted, however the judging will count them: under
---the item's own place or under every form of its id, the larger of the two. So an item the
---judging finds a fast seller is one here too.
---@param totals GuildSalesLedgerTotals
---@param exact integer|nil
---@param itemId integer
---@param piece boolean
---@return integer sales
local function GuildSales(totals, exact, itemId, piece)
    local byKey = exact and (totals.count[exact] or 0) or 0
    local held = not piece and Store.HeldUnderId(itemId) or nil
    if held == nil or held == exact then
        return byKey
    end
    local byId = 0
    for _, position in ipairs(type(held) == "table" and held or { held }) do
        byId = byId + (totals.count[position] or 0)
    end
    return math.max(byKey, byId)
end

---When the guilds' newest and second-newest sales of an item were, over the places GuildSales counts.
---@param totals GuildSalesLedgerTotals
---@param exact integer|nil
---@param itemId integer
---@param piece boolean
---@return integer|nil second
---@return integer|nil newest
local function GuildPace(totals, exact, itemId, piece)
    local positions = {}
    if exact then
        positions[1] = exact
    end
    local held = not piece and Store.HeldUnderId(itemId) or nil
    if held ~= nil and held ~= exact then
        for _, position in ipairs(type(held) == "table" and held or { held }) do
            if position ~= exact then
                positions[#positions + 1] = position
            end
        end
    end
    return QueryUtils.Pace(totals, positions)
end

---What the listings of one scan are estimated against, item by item, worked out on first asking.
---@param record GuildSalesLedgerTrader
---@param pieceNames table<string, integer>
---@param pieceSignatures table<integer, boolean>
---@param found table counts: { tsc, guild } items with that average
---@param fastSales integer the guilds' sales an item is a fast seller from (0: none is)
---@param wantGoes boolean|nil also work out what each item goes for as the judging takes it (the Market's index asks; it costs a link for some gear)
---(With wantGoes a seventh: the guilds' average alone where it counts, for gear of one name.)
---@return fun(item: integer): number|false, boolean, integer, integer|nil, integer|nil, number|false an item's estimate, whether it is a fast seller, the guilds' sales of it in the Days counted, when their second-newest and newest sales of it were, and (wantGoes) what it goes for
local function Estimator(record, pieceNames, pieceSignatures, found, fastSales, wantGoes)
    local totals = Query.Stats()
    ---@param position integer
    ---@return number|false estimate, boolean fast, integer sales, integer|nil second, integer|nil newest, number|false goes
    local function Work(position)
        local estimate, fast, sales, second, newest, goes, guildGoes = false, false, 0, nil, nil, false, nil
        -- Read off the item text's bytes: a store has thousands of items, and a string each would be megabytes.
        local text = record.items[position]
        local itemId, level, quality = StoreUtils.ItemNumbers(text)
        if not itemId then
            return estimate, fast, sales, second, newest, goes, guildGoes
        end
        local tsc
        if ownQuality[itemId] then
            tsc = FinderUtils.TscExact(TscEntry(itemId), quality)
        else
            tsc = FinderUtils.TscEstimate(TscEntry(itemId), quality)
        end
        local guild, certain, piece = nil, true, false
        if totals then
            local item = Store.FindItemLike(text, itemId)
            if not item and level >= MIN_GEAR_LEVEL then
                -- A scan keeps a set piece under its trait's own key: the ledger's piece of that name stands in.
                item = PieceOfName(text, pieceNames, pieceSignatures)
                piece = item ~= nil
            end
            guild, certain = GuildEstimate(totals, item, itemId, piece)
            sales = GuildSales(totals, item, itemId, piece)
            fast = fastSales > 0 and sales >= fastSales
            second, newest = GuildPace(totals, item, itemId, piece)
        end
        if tsc then
            found.tsc = found.tsc + 1
        end
        if guild then
            found.guild = found.guild + 1
        end
        estimate = FinderUtils.Estimate(tsc, guild)
        if tsc and not certain then
            -- The guilds' average may not come into the judging: then TSC's alone counts, which is no lower.
            estimate = tsc
        end
        if wantGoes then
            -- What the item goes for as the judging takes it (DealsUtils.Judge): the estimate above
            -- is an upper bound for picking would-be deals, and shown as a price it said 9,000 of
            -- a blue helm TSC has at 1,200 in blue. Worked out with no question to the game: a
            -- first question about an item costs add-on memory no collection gives back, and
            -- 0.20.1 asked one for every piece of gear (the Market died at 89 of 100 MB, the
            -- user's logs of 2026-12-05). TSC's part is the quality's average; where it has none,
            -- the item's, but for gear only where it is a set piece the ledger knows (other gear
            -- goes for its own quality or is not known to go for anything). A listing judged in
            -- full has the judging's own figure put in its place (IndexBuilder).
            local entry = TscEntry(itemId)
            local exact, whole = FinderUtils.TscExact(entry, quality), FinderUtils.TscWhole(entry)
            local tscGoes
            if piece then
                tscGoes = whole or exact
            elseif exact then
                tscGoes = exact
            elseif level < MIN_GEAR_LEVEL and not ownQuality[itemId] then
                tscGoes = whole
            end
            -- The guilds' part counts from MIN_GUILD_SALES sales, as in the judging.
            guildGoes = (guild and certain and sales >= DealsUtils.MIN_GUILD_SALES) and guild or nil
            goes = (tscGoes and guildGoes) and math.min(tscGoes, guildGoes) or tscGoes or guildGoes or false
        end
        return estimate, fast, sales, second, newest, goes, guildGoes
    end
    if wantGoes then
        -- The index asks about each place once (it keeps its own list of them): nothing is
        -- remembered here. Five lists a scan as long as its items were megabytes of a building.
        return Work
    end
    local known, fastKnown, salesKnown, secondKnown = {}, {}, {}, {}
    return function(position)
        local estimate = known[position]
        if estimate == nil then
            local fast, sales, second
            estimate, fast, sales, second = Work(position)
            known[position], fastKnown[position], salesKnown[position], secondKnown[position] = estimate, fast, sales, second
        end
        return estimate, fastKnown[position] == true, salesKnown[position] or 0, secondKnown[position]
    end
end

---A listing as a row of the screen.
---@param sale table { item, stack, price, expiry, seller, traderId } as a top list keeps it
---@return table|nil row nil where the scan is gone
local function RowOf(sale)
    local record = Scan.Record(sale[6])
    local key, quality, name = StoreUtils.ReadItem(record and record.items[sale[1]])
    if not key then
        return nil
    end
    -- (Gear under the highest level says its level: listings of every level are one item's.)
    local text = record.items[sale[1]]
    local level = FinderUtils.GearName(text) and FinderUtils.RankLabel(RankOf(text)) or ""
    if level ~= "" then
        name = GSL.Fmt("%s (%s)", name, level)
    end
    return { trader = sale[6], item = sale[1], key = key, quality = quality, name = name, stack = sale[2], price = sale[3], expiry = sale[4], seller = sale[5] }
end

---A listing against both averages, as a trader's search results judge it.
---@param row table
---@return integer|nil margin, integer|nil marginTsc, integer|nil marginGuild, number|nil tsc, number|nil guild, integer guildSales
local function Judge(row)
    local link = StoreUtils.LinkOfKey(row.key)
    if not link then
        return nil, nil, nil, nil, nil, 0
    end
    local guild, guildSales, second = Query.GuildAverage(link)
    local tsc = GSL.Tooltip.TscPrice(link)
    local margin, marginTsc, marginGuild = DealsUtils.Judge(row.price, row.stack, tsc, guild, guildSales, KEEP_SHARE)
    return margin, marginTsc, marginGuild, tsc, guild, guildSales, second
end

---Note an item the judging turned down that goes for its own quality: the next estimate of it is its quality's.
---@param row table
---@return boolean learned the item was not known as such
local function LearnOwnQuality(row)
    local link = StoreUtils.LinkOfKey(row.key)
    local _key, itemId, piece = GSL.Item.KeyOfLink(link or "")
    if not itemId or piece or ownQuality[itemId] or not GSL.Item.OwnQuality(link) then
        return false
    end
    if ownQualityKept >= OWN_QUALITY_KEPT then
        ownQuality, ownQualityKept = {}, 0
    end
    ownQuality[itemId] = true
    ownQualityKept = ownQualityKept + 1
    return true
end

-- ---------------------------------------------------------------- the readings

---The deals in every scan kept, or in one trader's.
---@param spec table { threshold: integer, quick: integer|nil, fastSales: integer|nil, traderId: integer|nil } Deals.Rule's, and one trader's scan alone where named
---@param onProgress fun(fraction: number)|nil
---@param onDone fun(rows: table[], summary: table) summary: { scans, listings, candidates, over, tsc, guild, rounds, crowded }
---@return GuildSalesLedgerJob
function Finder.Deals(spec, onProgress, onDone)
    local rule = { threshold = spec.threshold, quick = math.min(spec.quick or spec.threshold, spec.threshold), fastSales = spec.fastSales or 0, minTier = spec.minTier or 0 }
    -- The scans read for deals, and the scans the deals' items are counted in: every one, always.
    local allIds = Finder.TraderIds()
    local ids = allIds
    if spec.traderId then
        ids = Scan.Record(spec.traderId) and { spec.traderId } or {}
    end
    local now = GetTimeStamp()
    local startedMs = GetGameTimeMilliseconds()
    local totalBlocks = TotalBlocks(ids)
    local cursor = QueryUtils.NewCursor(ids, now)   -- a block whose last listing has run out is skipped
    local top, quickTop = QueryUtils.NewTop(FinderUtils.MAX_CANDIDATES), QueryUtils.NewTop(FinderUtils.MAX_QUICK)
    local me = GetDisplayName()
    -- The estimates of the scan being read: one scan's at a time, since a round is dozens of
    -- scans and each one's estimates are a table as long as its item list.
    local current, state, found = nil, nil, { tsc = 0, guild = 0 }
    local pieceNames, pieceSignatures, candidates = nil, nil, nil
    local listings, judged, rows = 0, 0, {}
    local round, learned, over = 1, 0, 0
    -- The last step: the other listings of the deals' items over every scan (FinderUtils.AddListed).
    local counting, listedByText, listedAt, countCursor, crowded = false, nil, nil, nil, 0
    local listedSkip = 0    -- the player's place among the sellers of the scan being counted
    return Query.Enqueue({
        label = "deals in scans",
        urgent = onProgress ~= nil,     -- the screen waits on it (QueryActions)
        Step = function(_job, deadlineMs)
            if counting then
                for _ = 1, BLOCKS_PER_FRAME do
                    local traderId, block = QueryUtils.NextBlock(countCursor, Scan.Record)
                    if not traderId then
                        -- Set each deal against the rest; one that the others leave under its floor is no deal.
                        local left = {}
                        for _, row in ipairs(rows) do
                            local record = Scan.Record(row.trader)
                            FinderUtils.SetAgainstOthers(row, listedByText[record and record.items[row.item] or ""], KEEP_SHARE)
                            if row.margin >= DealsUtils.Floor(row.sales, rule) then
                                left[#left + 1] = row
                            end
                        end
                        crowded = #rows - #left
                        rows = left
                        return true
                    end
                    if traderId ~= current then
                        current, listedAt = traderId, {}
                        listedSkip = MarketUtils.SellerPosition(Scan.Record(traderId).sellers, me)
                    end
                    FinderUtils.AddListed(listedByText, listedAt, block, Scan.Record(traderId).items, now, listedSkip)
                    if GetGameTimeMilliseconds() >= deadlineMs then
                        break
                    end
                end
                return false
            end
            if not candidates then
                if not pieceNames then
                    pieceNames, pieceSignatures = PieceNames()
                end
                for _ = 1, BLOCKS_PER_FRAME do
                    local traderId, block = QueryUtils.NextBlock(cursor, Scan.Record)
                    if not traderId then
                        -- The best would-be deals, then the best on fast sellers.
                        candidates = QueryUtils.SettleTop(top)
                        over = top.total - #candidates
                        local quick = QueryUtils.SettleTop(quickTop)
                        over = over + quickTop.total - #quick
                        for _, sale in ipairs(quick) do
                            candidates[#candidates + 1] = sale
                        end
                        return false
                    end
                    if traderId ~= current then
                        local record = Scan.Record(traderId)
                        current = traderId
                        local estimateOf = Estimator(record, pieceNames, pieceSignatures, found, rule.fastSales)
                        if rule.minTier > 0 then
                            -- An item not known to sell as fast as asked for takes no place among the
                            -- would-be deals (they are the best few hundred of a hundred thousand listings).
                            local inner = estimateOf
                            estimateOf = function(position)
                                local estimate, fast, sales, second = inner(position)
                                if estimate and DealsUtils.Tier(second, now) < rule.minTier then
                                    return false, fast, sales, second
                                end
                                return estimate, fast, sales, second
                            end
                        end
                        state = { estimateOf = estimateOf, skip = MarketUtils.SellerPosition(record.sellers, me) }
                    end
                    listings = listings + FinderUtils.AddCandidates(top, block, traderId, now, state.skip, state.estimateOf, KEEP_SHARE, rule.threshold, quickTop, rule.quick)
                    if GetGameTimeMilliseconds() >= deadlineMs then
                        break
                    end
                end
                if onProgress then
                    onProgress(totalBlocks > 0 and math.min(1, cursor.read / totalBlocks) or 1)
                end
                return false
            end
            for _ = 1, JUDGED_PER_FRAME do
                if judged >= #candidates then
                    break
                end
                judged = judged + 1
                local row = RowOf(candidates[judged])
                if row then
                    local margin, marginTsc, marginGuild, tsc, guild, guildSales, second = Judge(row)
                    local tier = DealsUtils.Tier(second, now)
                    -- A deal by its price, on an item not known to sell as fast as asked for, is none.
                    if margin and margin >= DealsUtils.Floor(guildSales, rule) and DealsUtils.Sells(tier, rule) then
                        row.margin, row.marginTsc, row.marginGuild = margin, marginTsc, marginGuild
                        -- The average for one the margin was worked out from: the lower of the two there are.
                        row.fromGuild = marginGuild ~= nil and margin == marginGuild
                        row.average = row.fromGuild and guild or tsc
                        -- The guilds' sales of it in the Days counted, and whether that makes it a fast seller.
                        row.sales, row.fast = guildSales, DealsUtils.Fast(guildSales, rule)
                        row.tier = tier
                        row.category = Finder.CategoryOf(StoreUtils.LinkOfKey(row.key))
                        rows[#rows + 1] = row
                    elseif LearnOwnQuality(row) then
                        learned = learned + 1
                    end
                end
                if GetGameTimeMilliseconds() >= deadlineMs then
                    break
                end
            end
            if judged < #candidates then
                return false
            end
            -- Would-be deals were left out while gear that goes for its own quality took places among
            -- the best: now that it is known, the scans are read again and it takes none.
            if over > 0 and learned > 0 and round < MAX_ROUNDS then
                round, learned, over = round + 1, 0, 0
                cursor, top, quickTop = QueryUtils.NewCursor(ids, now), QueryUtils.NewTop(FinderUtils.MAX_CANDIDATES), QueryUtils.NewTop(FinderUtils.MAX_QUICK)
                current, state, candidates = nil, nil, nil
                listings, judged, rows = 0, 0, {}
                found.tsc, found.guild = 0, 0
                return false
            end
            if #rows == 0 then
                return true
            end
            counting, listedByText, countCursor, current = true, {}, QueryUtils.NewCursor(allIds, now), nil
            for _, row in ipairs(rows) do
                local record = Scan.Record(row.trader)
                local text = record and record.items[row.item]
                if text and not listedByText[text] then
                    listedByText[text] = FinderUtils.NewListed(row.average)
                end
            end
            return false
        end,
        Done = function(_job, dropped)
            if dropped then
                return
            end
            local fast = 0
            for _, row in ipairs(rows) do
                if row.fast then
                    fast = fast + 1
                end
            end
            local summary = { scans = #ids, listings = listings, candidates = #candidates, over = over, tsc = found.tsc, guild = found.guild, rounds = round, crowded = crowded, fast = fast }
            GSL.Log("finder: %d deal(s) of %d gold or more%s%s in %d listing(s) of %d scan(s)%s; %d would-be deal(s) judged%s%s; %d no deal against %d or more cheaper listings of the item; averages for %d item(s) from TSC's table, %d from the guilds; %d item(s) known to go for their own quality; %d ms; %s",
                #rows, rule.threshold, rule.fastSales > 0 and GSL.Fmt(" (%d of them on fast sellers, sold %d times or more, from %d gold)", fast, rule.fastSales, rule.quick) or "",
                rule.minTier > 0 and GSL.Fmt(", on items with %s", DealsUtils.TIER_WORDS[rule.minTier]) or "",
                listings, #ids, spec.traderId and " (one trader's)" or "", #candidates, over > 0 and GSL.Fmt(", %d more left out", over) or "", round > 1 and GSL.Fmt(", in %d readings", round) or "",
                crowded, FinderUtils.CROWD,
                found.tsc, found.guild, ownQualityKept, GetGameTimeMilliseconds() - startedMs, GSL.MemText())
            -- One trader's deals are a scan's end's to tell, not the screen's to show: not kept.
            if not spec.traderId then
                Finder.Keep("deals", spec, rows, summary)
            end
            onDone(rows, summary)
        end,
    })
end

-- ---------------------------------------------------------------- the index: one record an item
--
-- Every scan kept, read once into one record per item (an item is its text, the same string in
-- every scan that lists the link), kept until the scans, the deals' rule or the averages change.
-- The one table (Finder.Trade) is cut and ordered from it without reading a scan: a tick, a word
-- or an order costs a walk over the items, not over the listings. Columns of plain numbers by
-- item, not a table an item: twenty thousand items are megabytes either way, and a table each
-- would be three times as many.
--   text      the item ("key;quality;name")
--   est       what one goes for (the deals' estimate: TSC's and the guilds'), false where unknown
--   sales     the guilds' sales of it in the Days counted
--   count, units, total     its listings by others, their units, and what they all cost
--   lo        the lowest price for one
--   loAt      the trader that has it at that price (the first read, of several): where the
--             tooltip's Location and Seen come from
--   soonest   when its listing nearest its end runs out: the one up the longest
--   traders   how many traders list it
--   deal      [item] = the listing of it that is a deal (a row as Finder.Deals makes them); few
--   gone      [item] = listings of it kept as gone between scans (GoneActions); few
--
-- Gear of one name is one item, whatever its trait, quality, level, style and enchantment
-- (FinderUtils.GearName, GearVerdict): `byText` has every kind's text for it, and
--   byName    [name and level] = the item, for every text that may be gear's (the first of a name and level: FinderUtils.GearKey)
--   kinds     [item] = how many kinds of it the listings read hold; only gear of two or more
--   tscLow    [item] = the lowest of TSC's averages for its kinds of the level its row shows; the same items
--   rankEst, rankTsc  [item * RANK_SPAN + rank] = the lowest figure, and the lowest of TSC's, for its kinds of a level (GoesAt)
-- Its `text` is its cheapest listing's kind (the row's quality, icon and tooltip), and `est` the
-- lowest average there is for any kind of it of that kind's level, TSC's or the guilds' (the user: "use the cheapest
-- of the TSE averages for the item and put them all together in our own list. When they are
-- aggregated, the icon you should show is for whatever the lowest-price one is").
local MAX_JUDGED = 1500         -- would-be deals judged in full a building: each is questions to the game
local TRADE_PER_FRAME = 4000    -- items looked at a frame when the table is cut from the index
-- How far a building is, by its parts (the user, 2026-12-06: "The rerender progress always goes
-- to 89% before freezing a sec then rendering"): until 0.27.0 the reading of the scans was nine
-- tenths and the last tenth was never counted, so the figure stood at 89% while the would-be
-- deals were judged and the scans read once more, and then the table came. First figures, to
-- be set from the "its time" line of a console's log.
local SHARE = { read = 0.55, judge = 0.15, count = 0.30 }    -- one table: the builder's last function is at Lua's 60 upvalues
local SHARE_BUILD = 0.92        -- of the table's reading, where the index is built or put right for it: the rest is the cut of its rows

---@param rule table Deals.Rule's
---@return string what an index stands on, beside the scans
local function IndexSignature(rule)
    return string.format("%d/%d/%d/%d", rule.threshold, rule.quick, rule.fastSales, Query.Revision())
end

-- The game names 100 MB as the add-on pool's size and switches every add-on off at 90 (field:
-- the perf review's records, and 89.72 in the user's logs of 2026-12-05). A reading that would
-- come near it is not begun: no table is better than no add-ons.
local POOL_OFF_MB = 90
local POOL_STOP_MB = 87     -- a building under way is let go of here
local INDEX_ROOM_MB = 8     -- what building the index has taken at most (6 to 9 MB over 24 scans, the same logs)
local ROWS_ROOM_MB = 2      -- what a table of rows from the index takes

---@return boolean the index is being built (a job dropped mid-way leaves the building for the next)
function Finder.IsBuilding()
    return building ~= nil
end

---@param needMb number
---@return number|nil used the pool, in MB, where it has no room for that much more; nil where it has (or the client has no pool)
function Finder.NoRoom(needMb)
    local used = GSL.PoolMb()
    if not used or used + needMb < POOL_OFF_MB then
        return nil
    end
    -- Twice: the console's collector leaves much standing after one.
    pcall(collectgarbage, "collect")
    pcall(collectgarbage, "collect")
    used = GSL.PoolMb() or used
    if used + needMb < POOL_OFF_MB then
        return nil
    end
    return used
end

---The add-on pool has reached the point a building is let go at. Before that, once a building:
---two collections, since most of what stands there is as a rule garbage the console has not come
---for (the user, 2026-12-05: "I got a memory error that I'm at 90 MB ... I back out, and
---apparently I'm only at 76"). The building's own tables are in use and stay.
---@param state table the building's or the job's own, to remember that it was done
---@param used number the pool, in MB
---@return number|nil used the pool where it is still at the point after that; nil where there is room again
local function StillNoRoom(state, used)
    if state.squeezed then
        return used
    end
    state.squeezed = true
    local startedMs = GetGameTimeMilliseconds()
    pcall(collectgarbage, "collect")
    pcall(collectgarbage, "collect")
    local after = GSL.PoolMb() or used
    GSL.Count("collectionsAtTheLimit")
    GSL.Log("finder: the add-on pool reached %.1f MB while the scans were read: %.1f after two collections of %d ms together", used, after, GetGameTimeMilliseconds() - startedMs)
    if after >= POOL_STOP_MB then
        return after
    end
    return nil
end

---@return table|nil the index, where what it was built from still stands
IndexHeld = function()
    local held = index
    if not held then
        return nil
    end
    local age = GetTimeStamp() - held.at
    if held.signature ~= IndexSignature(Deals.Rule()) or age > KEPT_MAX_AGE_S or (held.salesAdded ~= Query.SalesAdded() and age > JUDGED_FRESH_S) then
        index, pendingUpdate, collectDue = nil, nil, true
        return nil
    end
    return held
end

---Whether the items of a name are gear, so that every kind of it is one item (FinderUtils.GearName).
---The ledger's set pieces are; of any other name the game is asked once, about the one item in
---hand: a first question about an item costs add-on memory no collection gives back, so only a
---name two items share is asked about, and none with the pool near a building's stop.
---@param name string
---@param itemText string an item of that name
---@param pieceNames table<string, integer> the ledger's set pieces by name
---@return boolean
local function GearVerdict(name, itemText, pieceNames)
    local verdict = gearNames[name]
    if verdict ~= nil then
        return verdict
    end
    if pieceNames[name] then
        verdict = true
    else
        local used = GSL.PoolMb()
        if used and used >= POOL_STOP_MB - GEAR_ASK_ROOM_MB then
            -- Each its own, and for the UI load: asked later, a putting right would join the
            -- next kind to an item whose earlier kinds stand as items of their own.
            GSL.Count("gearNamesNotAsked")
            gearNames[name], gearNamesUnasked[name] = false, true
            gearNamesKept = gearNamesKept + 1
            return false
        end
        local link = StoreUtils.LinkOfKey(StoreUtils.KeyOfItem(itemText) or "")
        -- Gear is weapons, armour and jewelry that are no companion's, of a set collection or not (AskCategory).
        verdict = link ~= nil and FinderUtils.GEAR[Finder.CategoryOf(link)] == true
        GSL.Count("gearNamesAsked")
    end
    if gearNamesKept >= GEAR_NAMES_KEPT then
        -- Begun anew, but for the names not asked about for want of room: those stay each its own.
        local keptOn, count = {}, 0
        for known, was in pairs(gearNames) do
            if was == false and gearNamesUnasked[known] then
                keptOn[known], count = false, count + 1
            end
        end
        gearNames, gearNamesKept = keptOn, count
    end
    gearNames[name] = verdict
    gearNamesKept = gearNamesKept + 1
    return verdict
end

---Build the index, or put one right. A job's steps: call until it returns true.
---
---Putting right (`update`): the index held is the one worked on, and only its items named in
---`update.touched` are read, each from nothing: their figures are emptied here and filled from
---every scan kept, as a building fills them, and the best listing of each is judged anew. An
---item no scan lists any longer is left with no listing. Items the index has not met are taken
---in as a building takes them. So after a scan the items of the scans that left and came are as
---a building would have them, and no other item is looked at: a store's scan is some thousand
---items of twenty thousand, and nothing the size of the index is made or thrown away.
---@param rule table Deals.Rule's
---@param onProgress fun(fraction: number)|nil
---@param update table|nil { held: the index, touched: table<integer, boolean> }
---@return fun(deadlineMs: integer): boolean step
local function IndexBuilder(rule, onProgress, update)
    local ids = Finder.TraderIds()
    local now = GetTimeStamp()
    local startedMs = GetGameTimeMilliseconds()
    local totalBlocks = math.max(1, TotalBlocks(ids))
    local cursor = QueryUtils.NewCursor(ids, now)
    local me = GetDisplayName()
    local floorKeep = math.min(rule.threshold, rule.quick)
    local built = update and update.held or { n = 0, byText = {}, text = {}, est = {}, sales = {}, count = {}, units = {}, total = {}, lo = {}, soonest = {}, traders = {}, deal = {}, gone = {},
        seen = {}, pace = {}, loAt = {}, byName = {}, kinds = {}, tscLow = {}, token = {}, at = now, signature = IndexSignature(rule), salesAdded = Query.SalesAdded(), scans = #ids }
    local byName, kinds, tscLow = built.byName, built.kinds, built.tscLow
    built.avg = built.avg or {}     -- [item] = its average, where its listings say it goes for less (Going)
    built.loStack = built.loStack or {}     -- [item] = how many its cheapest listing is of (the Market's "500 x 200")
    built.rankEst, built.rankTsc = built.rankEst or {}, built.rankTsc or {}
    local folded = {}   -- while building: the kinds of gear (their texts) taken into their item's figures
    local asked = GSL.diagnostics.counters.gearNamesAsked or 0
    local byText, text, est, sales, count, units, total, lo, soonest, traders = built.byText, built.text, built.est, built.sales, built.count, built.units, built.total, built.lo,
        built.soonest, built.traders
    -- Putting right: the items it is for, emptied; `met` says which of them a listing was found of.
    local touched, met, touchedCount = update and update.touched or nil, update and {} or nil, 0
    if touched then
        for item in pairs(touched) do
            touchedCount = touchedCount + 1
            count[item], units[item], total[item], traders[item] = 0, 0, 0, 0
            lo[item], soonest[item], built.seen[item], built.deal[item], built.gone[item], built.pace[item] = nil, nil, nil, nil, nil, nil
            built.loAt[item] = nil
            built.loStack[item] = nil
            -- What its listings said it goes for is theirs: its average is back until they are read again.
            if built.avg[item] then
                est[item], built.avg[item] = built.avg[item], nil
            end
            -- Gear is read as a building reads it: one kind's until a second is met.
            kinds[item], tscLow[item] = nil, nil
        end
        -- And its levels' figures (a few thousand slots in all, walked once a putting right).
        for _, slots in ipairs({ built.rankEst, built.rankTsc }) do
            for slot in pairs(slots) do
                if touched[math.floor(slot / RANK_SPAN)] then
                    slots[slot] = nil
                end
            end
        end
    end
    local fresh = {}    -- the items a deal was found for in this building: set against the other listings at its end
    local lastTrader, best = {}, {}     -- while building: the trader an item was last seen at; [item] = its listing that would leave the most
    local upper = {}                    -- while building: each item's estimate, an upper bound that picks the would-be deals
    local unbound = {}                  -- while building: items that may be gear and have no estimate of their own (a kind met later may give one)
    local itemOfShared = {}             -- while building: the scan being read's places -> items
    local found = { tsc = 0, guild = 0 }
    local pieceNames, pieceSignatures
    local current, state = nil, nil
    local listings = 0
    -- What went between scans, by item key: asked of an item when it is first met.
    -- And when the newest two of them went that count as sales (not the player's own purchases,
    -- nor a listing its seller put up anew): with the guilds' own sales, how fast the item sells.
    local goneByKey, anyGone = {}, false
    local goneNewest, goneSecond = {}, {}
    for _, traderId in ipairs(ids) do
        local record = GSL.Gone and GSL.Gone.Record(traderId) or nil
        for _, block in ipairs(record and record.blocks or {}) do
            GSL.GoneUtils.Each(block, function(key, _stack, _price, goneAt, kind, windowHours)
                local bought, _cheaper, reposted = GSL.GoneUtils.ReadKind(kind)
                -- When it went is known to the stretch between the two scans, and no closer:
                -- for how fast the item sells it counts from that stretch's beginning. Until
                -- 0.28.0 it counted from its end, the later scan: two listings gone between
                -- scans three weeks apart read as "two sales in a day" on the day of the
                -- second scan (found on the user's asking, 2026-12-06: "double-check the
                -- cadence for the how often it sells column").
                goneAt = goneAt - (windowHours or 0) * 3600
                -- Counted: what may have sold. Not what the player bought himself, nor a listing
                -- its seller put up anew; before 0.20.1 those counted too, so one's own purchase
                -- read as "went between scans" and made the item a scalp candidate.
                if not bought and not reposted then
                    goneByKey[key] = (goneByKey[key] or 0) + 1
                    anyGone = true
                    local newest = goneNewest[key] or 0
                    if goneAt > newest then
                        goneNewest[key], goneSecond[key] = goneAt, newest > 0 and newest or goneSecond[key]
                    elseif goneAt > (goneSecond[key] or 0) then
                        goneSecond[key] = goneAt
                    end
                end
            end)
        end
    end
    -- What the listings say an item goes for (the user, 2026-12-05: "it said it goes for 867 or
    -- 829, which is the TSC average, but there's tons of listings for it at 700 ... Just make
    -- sure we're using the correct comparison"): where CROWD listings of it over every scan lie
    -- under its average, the CROWD-th cheapest of them is what it goes for (FinderUtils.Going):
    -- one or two cheap listings are deals, three are the price. While building: each item's
    -- cheapest three under its average.
    local low1, low2, low3 = {}, {}, {}
    local recount = {}      -- while building: items whose average changed after listings of theirs were read: counted anew
    -- Where the third cheapest is a bargain itself (under half the average), a crowd between
    -- half the average and the average is the price instead (FinderUtils.GoingOf): those few
    -- items (`bandCheck`) have their cheapest three of that band kept in the pass that counts.
    local band1, band2, band3 = {}, {}, {}
    local bandCheck = {}
    local Eligible = FinderUtils.Eligible
    local function KeepLowest(first, second, third, item, each)
        local lowest = first[item]
        if not lowest or each < lowest then
            first[item], second[item], third[item] = each, lowest, second[item]
            return
        end
        local next = second[item]
        if not next or each < next then
            second[item], third[item] = each, next
        elseif not third[item] or each < third[item] then
            third[item] = each
        end
    end
    local function Crowded(item, each)
        KeepLowest(low1, low2, low3, item, each)
    end
    local function Banded(item, each)
        KeepLowest(band1, band2, band3, item, each)
    end

    ---Gear's figures by level. With a kind: its figures are taken into its level's. Then the
    ---item's own (`est`, `upper`, `tscLow`) are those of the level its cheapest listing is of.
    ---@param item integer
    ---@param itemText string|nil a kind whose figures are given; nil: the item's cheapest listing is of another kind now
    ---@param goes number|nil the lowest average of the kind, TSC's or the guilds'
    ---@param tsc number|nil TSC's lowest for the kind
    local function Level(item, itemText, goes, tsc)
        local rankEst, rankTsc = built.rankEst, built.rankTsc
        if itemText then
            local slot = item * RANK_SPAN + RankOf(itemText)
            if goes and (not rankEst[slot] or goes < rankEst[slot]) then
                rankEst[slot] = goes
            end
            if tsc and (not rankTsc[slot] or tsc < rankTsc[slot]) then
                rankTsc[slot] = tsc
            end
        end
        local slot = item * RANK_SPAN + RankOf(text[item])
        local figure = rankEst[slot] or false
        tscLow[item] = rankTsc[slot]
        est[item], upper[item] = figure, figure
        recount[item] = true    -- its listings read so far were set against another figure, or another level's
    end

    ---@param item integer
    ---@param itemText string a listing's kind
    ---@return boolean the listing is one of those that say what the item goes for: of the level its figure is of (any, where the item is not gear of several kinds)
    local function OfItsLevel(item, itemText)
        return not kinds[item] or RankOf(itemText) == RankOf(text[item])
    end

    ---A kind of gear taken into its item's figures: what the item goes for is the lowest average
    ---there is for any kind of it of a level (Level), its sales the most the guilds sold of one,
    ---and what went between scans is every kind's together.
    ---@param item integer
    ---@param itemText string the kind
    ---@param position integer its place in the scan being read
    ---@param estimateOf function the scan's (Estimator)
    local function Fold(item, itemText, position, estimateOf)
        folded[itemText] = true
        kinds[item] = kinds[item] + 1
        local _estimate, _fast, sold, soldSecond, soldNewest, _goes, guildGoes = estimateOf(position)
        local itemId, _level, quality = StoreUtils.ItemNumbers(itemText)
        local tsc = itemId and FinderUtils.TscLowest(TscEntry(itemId), quality) or nil
        local goes = tsc
        if guildGoes and (not goes or guildGoes < goes) then
            goes = guildGoes
        end
        Level(item, itemText, goes, tsc)
        if sold > sales[item] then
            sales[item] = sold
        end
        local second = soldSecond
        if anyGone then
            local key = string.match(itemText, "^[^;]*")
            local goneCount = goneByKey[key]
            if goneCount then
                built.gone[item] = (built.gone[item] or 0) + goneCount
                second = DealsUtils.Second(soldNewest, soldSecond, goneNewest[key], goneSecond[key])
            end
        end
        if second and (not built.pace[item] or second > built.pace[item]) then
            built.pace[item] = second
        end
    end

    local phase = "read"
    local candidates, judged, at, deals, over = nil, 0, 0, 0, 0
    local listedOf, countCursor, countItems, crowded, lowered = nil, nil, nil, 0, 0
    local listedSkip = 0    -- the player's place among the sellers of the scan being counted

    local function Read(deadlineMs)
        if not pieceNames then
            pieceNames, pieceSignatures = PieceNames()
        end
        for _ = 1, BLOCKS_PER_FRAME do
            local traderId, block = QueryUtils.NextBlock(cursor, Scan.Record)
            if not traderId then
                return true
            end
            if traderId ~= current then
                local record = Scan.Record(traderId)
                current = traderId
                -- One list of places for every scan in turn, emptied between them: a new one a scan was garbage the console is slow to give back.
                for position in pairs(itemOfShared) do
                    itemOfShared[position] = nil
                end
                state = { items = record.items, estimateOf = Estimator(record, pieceNames, pieceSignatures, found, rule.fastSales, true), skip = MarketUtils.SellerPosition(record.sellers, me),
                    itemOf = itemOfShared, at = record.at or 0 }
            end
            local items, itemOf, estimateOf, skip = state.items, state.itemOf, state.estimateOf, state.skip
            StoreUtils.EachSale(block, function(position, stack, price, time, seller)
                if time < now or stack <= 0 or price <= 0 or (skip > 0 and seller == skip) then
                    return
                end
                local item = itemOf[position]
                if item == nil then
                    local itemText = items[position]
                    item = byText[itemText]
                    local first = false     -- its first listing in this building: its figures begin here
                    local joined = false    -- a kind of gear the index has not met, of a name it has: the same item
                    if not item then
                        local gearKey, name = GearKeyOf(itemText)
                        local named = gearKey and byName[gearKey] or nil
                        if named and GearVerdict(name, itemText, pieceNames) then
                            item, joined = named, true
                        else
                            item = built.n + 1
                            built.n = item
                            byText[itemText], text[item] = item, itemText
                            first = true
                            if touched then
                                -- New in this putting right: among the items it is for, so a
                                -- putting right begun again reads it again and does not leave it
                                -- as the pass before did (found in review, 2026-12-05).
                                touched[item] = true
                            end
                            if gearKey and not named then
                                byName[gearKey] = item
                            end
                        end
                    end
                    if touched and not first then
                        if not touched[item] then
                            if joined then
                                -- A new kind of an item this putting right is not for (QueueUpdate
                                -- and OnScans take such an item in; this is for a way they miss):
                                -- begun again with the item in it.
                                GSL.Count("gearKindsMetUntouched")
                                Adjusted(built, item)
                            end
                            item, joined = false, false
                        elseif not met[item] then
                            -- Its first listing in this putting right: read from nothing, as a
                            -- building reads it. Gear is this one kind's until a second is met.
                            first = true
                            if joined then
                                byText[itemText], joined = item, false
                            end
                            text[item] = itemText
                        elseif not joined and kinds[item] == nil and text[item] ~= itemText then
                            joined = true   -- a kind of gear the index knew, met after another: it joins as in a building
                        end
                    end
                    if joined then
                        byText[itemText] = item
                    end
                    local gear = item and (joined or kinds[item] ~= nil)
                    if first then
                        if met then
                            met[item] = true
                        end
                        local estimate, _fast, sold, soldSecond, soldNewest, goes = estimateOf(position)
                        -- Gear whose first kind has no average may get one from a kind met later: its cheapest listing is kept for then.
                        unbound[item] = (not estimate and FinderUtils.GearName(itemText) ~= nil) or nil
                        -- `upper` (an upper bound) picks the would-be deals; `est` is what the
                        -- item goes for: the Goes For column, the price bands, the scalp rule.
                        upper[item], est[item], sales[item] = estimate, goes, sold
                        count[item], units[item], total[item], traders[item] = 0, 0, 0, 0
                        local second = soldSecond
                        if anyGone then
                            local key = string.match(itemText, "^[^;]*")
                            local goneCount = goneByKey[key]
                            if goneCount then
                                built.gone[item] = goneCount
                                second = DealsUtils.Second(soldNewest, soldSecond, goneNewest[key], goneSecond[key])
                            end
                        end
                        -- When the second-newest sale known of it was: its pace (DealsUtils.Tier).
                        built.pace[item] = second
                    end
                    if gear then
                        if kinds[item] == nil then
                            -- A second kind of the name: the item, one kind's until now, is the gear's.
                            -- Its first kind's averages are in its figures; TSC's lowest for it joins them.
                            local firstText = text[item]
                            kinds[item], folded[firstText] = 1, true
                            local itemId, _level, quality = StoreUtils.ItemNumbers(firstText)
                            local tsc = itemId and FinderUtils.TscLowest(TscEntry(itemId), quality) or nil
                            local goes = est[item] or nil
                            if tsc and (not goes or tsc < goes) then
                                goes = tsc
                            end
                            Level(item, firstText, goes, tsc)
                        end
                        if not folded[itemText] then
                            Fold(item, itemText, position, estimateOf)
                        end
                    end
                    itemOf[position] = item
                end
                if not item then
                    return
                end
                listings = listings + 1
                local each = price / stack
                count[item], units[item], total[item] = count[item] + 1, units[item] + stack, total[item] + price
                if not lo[item] or each < lo[item] then
                    lo[item], built.loAt[item] = each, traderId
                    built.loStack[item] = stack
                    if kinds[item] and text[item] ~= items[position] then
                        text[item] = items[position]    -- gear is shown as its cheapest listing's kind
                        Level(item)                     -- and goes for what that kind's level does
                    end
                end
                if not soonest[item] or time < soonest[item] then
                    soonest[item] = time
                end
                local goes = est[item]
                if goes and each < goes and OfItsLevel(item, items[position]) then
                    Crowded(item, each)
                end
                if lastTrader[item] ~= traderId then
                    lastTrader[item], traders[item] = traderId, traders[item] + 1
                    -- When it was last seen for sale: the newest of the scans that hold it.
                    if not built.seen[item] or state.at > built.seen[item] then
                        built.seen[item] = state.at
                    end
                end
                -- The listing that would leave the most, where that is a deal's worth: judged in full later.
                local estimate = upper[item]
                if not estimate and (unbound[item] or kinds[item]) then
                    -- (Or gear whose cheapest listing's level has none yet: a kind of that level met later may give one.)
                    -- No figure yet to set it against: the cheapest, without a margin. Judged at
                    -- the end of the reading where a second kind made the item gear with a
                    -- figure, and let go where none did.
                    local kept = best[item]
                    if not kept then
                        best[item] = { position, stack, price, time, seller, traderId, nil }
                    elseif each < kept[3] / kept[2] then
                        kept[1], kept[2], kept[3], kept[4], kept[5], kept[6], kept[7] = position, stack, price, time, seller, traderId, nil
                    end
                elseif estimate then
                    local margin = DealsUtils.Margin(price, stack, estimate, KEEP_SHARE)
                    if margin >= floorKeep and margin >= DealsUtils.Floor(sales[item], rule) then
                        local kept = best[item]
                        if not kept then
                            best[item] = { position, stack, price, time, seller, traderId, margin }
                        elseif (kinds[item] and each < kept[3] / kept[2]) or (not kinds[item] and margin > kept[7]) then
                            -- (Gear's bound falls as its kinds are read, so its margins do not compare: the cheapest.)
                            kept[1], kept[2], kept[3], kept[4], kept[5], kept[6], kept[7] = position, stack, price, time, seller, traderId, margin
                        end
                    end
                end
            end)
            if GetGameTimeMilliseconds() >= deadlineMs then
                break
            end
        end
        if onProgress then
            onProgress(SHARE.read * math.min(1, cursor.read / totalBlocks))
        end
        return false
    end

    -- A would-be deal judged as a trader's search results judge it; gear found to go for its own
    -- quality is learned, and what is known of it by now spares the next of its kind the judging.
    local JudgeOne
    local function JudgeNext()
        at = at + 1
        local item = candidates[at]
        local was = est[item]
        JudgeOne(item)
        if est[item] ~= was then
            recount[item] = true    -- judged in full it goes for another figure: its listings are counted against that
        end
    end
    JudgeOne = function(item)
        local sale = best[item]
        local gear = kinds[item] ~= nil
        local itemId, _level, quality = StoreUtils.ItemNumbers(text[item])
        if not gear and itemId and ownQuality[itemId] then
            local exact = FinderUtils.TscExact(TscEntry(itemId), quality)
            if not exact or DealsUtils.Margin(sale[3], sale[2], exact, KEEP_SHARE) < floorKeep then
                est[item] = exact or false
                return
            end
        end
        judged = judged + 1
        local row = RowOf(sale)
        if not row then
            return
        end
        local margin, marginTsc, marginGuild, tsc, guild, guildSales, second = Judge(row)
        local low = gear and tscLow[item] or nil
        if low and (not tsc or low < tsc) then
            -- Gear: TSC's average is the lowest for any kind of it, not this kind's.
            tsc = low
            margin, marginTsc, marginGuild = DealsUtils.Judge(row.price, row.stack, tsc, guild, guildSales, KEEP_SHARE)
        end
        -- Judged in full, what it goes for is known for certain: the lower of the two averages
        -- there are (the guilds' from MIN_GUILD_SALES sales), in place of the index's own reckoning.
        local guildCounts = guild and (guildSales or 0) >= DealsUtils.MIN_GUILD_SALES and guild or nil
        local goes = (tsc and guildCounts) and math.min(tsc, guildCounts) or tsc or guildCounts or false
        -- (Gear keeps the lower figure another kind gave it, also where this kind gives none.)
        if not (gear and est[item] and (not goes or est[item] < goes)) then
            est[item] = goes
        end
        if margin and margin >= DealsUtils.Floor(guildSales, rule) then
            row.margin, row.marginTsc, row.marginGuild = margin, marginTsc, marginGuild
            row.fromGuild = marginGuild ~= nil and margin == marginGuild
            row.average = row.fromGuild and guild or tsc
            row.sales, row.fast = guildSales, DealsUtils.Fast(guildSales, rule)
            row.tier = DealsUtils.Tier(second, GetTimeStamp())
            built.deal[item] = row
            fresh[#fresh + 1] = item
            deals = deals + 1
        elseif not gear then
            LearnOwnQuality(row)
        end
    end

    -- The last of a building: what the listings say an item goes for takes the place of its
    -- average where it is less, and a deal is a deal against that.
    local function Going()
        -- `avg` keeps the average of an item its listings lowered: it says the figure is the
        -- listings', and gives the average back when a putting right finds none of them left
        -- (found in review, 2026-12-05: the lowered figure outlived the listings it was of).
        local avg = built.avg
        local share = MarketUtils.BARGAIN_SHARE
        for item, second in pairs(low2) do
            local goes = est[item]
            local going = goes and low3[item] or nil
            if going then
                -- Three bargains or more: a crowd above them is the price, where there is one (FinderUtils.GoingOf).
                if going < goes * share and band3[item] then
                    going = band3[item]
                end
            elseif goes and count[item] == 2 and Eligible(low1[item], goes) then
                going = second      -- two listings in all, neither a bargain, none above the average
            end
            if going and going < goes then
                avg[item], est[item] = goes, going
                lowered = lowered + 1
            end
        end
        -- One figure for the row and its deal: the Goes For column is what the Profit is of.
        for _, item in ipairs(fresh) do
            local row = built.deal[item]
            local goes = row and est[item]
            if goes then
                if goes ~= row.average then
                    row.average = goes
                    row.margin = DealsUtils.Margin(row.price, row.stack, goes, KEEP_SHARE)
                end
                row.fromListed = avg[item] ~= nil
            end
            if row and row.margin < DealsUtils.Floor(row.sales, rule) then
                built.deal[item] = nil
                crowded = crowded + 1
            end
        end
    end

    -- How far the building is and how long its parts took, for whoever waits and for the log.
    -- (One table: the function below is at the 60 upvalues Lua allows a function.)
    local tell = {}
    do
        local spent, mark = {}, startedMs
        ---A part ("read", "judge", "count") is this far, 0 to 1.
        function tell.Far(part, fraction)
            if onProgress then
                local before = part == "read" and 0 or (part == "judge" and SHARE.read or SHARE.read + SHARE.judge)
                onProgress(before + SHARE[part] * math.max(0, math.min(1, fraction)))
            end
        end
        function tell.CountFar()
            tell.Far("count", countCursor.read / totalBlocks)
        end
        ---A part ended: how long it took. The last one says all three.
        function tell.Ended(part)
            local nowMs = GetGameTimeMilliseconds()
            spent[part], mark = nowMs - mark, nowMs
            if part == "count" then
                GSL.Log("finder: index: its time: the scans read in %d ms, %d would-be deal(s) judged in %d ms, %s",
                    spent.read or 0, judged, spent.judge or 0, tell.skipped and "the scans not read once more: nothing to count" or GSL.Fmt("the scans read once more for what the listings ask in %d ms", spent.count))
            end
        end
    end

    return function(deadlineMs)
        if phase == "read" then
            if Read(deadlineMs) then
                candidates = {}
                for item, sale in pairs(best) do
                    if kinds[item] then
                        -- Gear's cheapest listing against what the gear goes for, every kind read.
                        -- (The cheapest and no other: what the gear goes for is that listing's level's.)
                        local margin = est[item] and sale[3] / sale[2] <= (built.lo[item] or 0) and DealsUtils.Margin(sale[3], sale[2], est[item], KEEP_SHARE) or nil
                        sale[7] = (margin and margin >= floorKeep and margin >= DealsUtils.Floor(sales[item], rule)) and margin or nil
                    end
                    if sale[7] then
                        candidates[#candidates + 1] = item
                    end
                end
                table.sort(candidates, function(a, b)
                    if best[a][7] ~= best[b][7] then
                        return best[a][7] > best[b][7]
                    end
                    return a < b
                end)
                phase = "judge"
                tell.Ended("read")
            end
            return false
        elseif phase == "judge" then
            for _ = 1, JUDGED_PER_FRAME do
                if at >= #candidates or judged >= MAX_JUDGED then
                    break
                end
                JudgeNext()
                if GetGameTimeMilliseconds() >= deadlineMs then
                    break
                end
            end
            if at < #candidates and judged < MAX_JUDGED then
                tell.Far("judge", math.max(at / #candidates, judged / MAX_JUDGED))
                return false
            end
            tell.Ended("judge")
            tell.Far("judge", 1)
            over = #candidates - at
            local share = MarketUtils.BARGAIN_SHARE
            for item, third in pairs(low3) do
                local goes = est[item]
                if goes and third < goes * share then
                    bandCheck[item] = true
                end
            end
            if deals == 0 and next(recount) == nil and next(bandCheck) == nil then
                Going()
                phase, tell.skipped = "done", true
                return false
            end
            -- The scans once more, for two things. The deals against the other listings of their
            -- items, counted over every scan as Finder.Deals does: only the deals found now, one
            -- held from before has been set against the others already. And the items to count
            -- anew for what their listings say they go for. By item: gear's every kind is a
            -- listing of it (byText has each kind's text).
            listedOf = {}
            for _, item in ipairs(fresh) do
                listedOf[item] = FinderUtils.NewListed(built.deal[item].average)
            end
            for item in pairs(recount) do
                low1[item], low2[item], low3[item] = nil, nil, nil
            end
            countCursor, current = QueryUtils.NewCursor(ids, now), nil
            phase = "count"
            return false
        elseif phase == "count" then
            for _ = 1, BLOCKS_PER_FRAME do
                local traderId, block = QueryUtils.NextBlock(countCursor, Scan.Record)
                if not traderId then
                    -- (How many others there are, for the words beside a deal; Going has the last word on what it leaves.)
                    for _, item in ipairs(fresh) do
                        FinderUtils.SetAgainstOthers(built.deal[item], listedOf[item], KEEP_SHARE)
                    end
                    Going()
                    phase = "done"
                    return false
                end
                if traderId ~= current then
                    current, countItems = traderId, Scan.Record(traderId).items
                    for position in pairs(itemOfShared) do
                        itemOfShared[position] = nil
                    end
                    listedSkip = MarketUtils.SellerPosition(Scan.Record(traderId).sellers, me)
                end
                StoreUtils.EachSale(block, function(position, stack, price, time, seller)
                    if time < now or stack <= 0 or price <= 0 or (listedSkip > 0 and seller == listedSkip) then
                        return
                    end
                    local item = itemOfShared[position]
                    if item == nil then
                        item = byText[countItems[position] or ""] or false
                        if item and not (listedOf[item] or recount[item] or bandCheck[item]) then
                            item = false
                        end
                        itemOfShared[position] = item
                    end
                    if not item then
                        return
                    end
                    local each = price / stack
                    local listed = listedOf[item]
                    if listed then
                        FinderUtils.CountListed(listed, each)
                    end
                    local goes = est[item]
                    if goes and each < goes and OfItsLevel(item, countItems[position]) then
                        if recount[item] then
                            Crowded(item, each)
                        end
                        if (recount[item] or bandCheck[item]) and Eligible(each, goes) then
                            Banded(item, each)
                        end
                    end
                end)
                if GetGameTimeMilliseconds() >= deadlineMs then
                    break
                end
            end
            tell.CountFar()
            return false
        end
        tell.Far("count", 1)
        tell.Ended("count")
        if update then
            -- The figures of the whole, counted from the items: the items put right had theirs emptied.
            local all, dealsHeld = 0, 0
            for item = 1, built.n do
                all = all + count[item]
            end
            for _ in pairs(built.deal) do
                dealsHeld = dealsHeld + 1
            end
            built.listings, built.deals, built.scans, built.adjusted, built.left = all, dealsHeld, #ids, nil, nil
            GSL.Count("indexUpdated")
            GSL.Log("finder: index put right: %d of %d item(s), the items of the scans that left and came, read from %d scan(s): %d listing(s) of theirs; %d deal(s) among them (%d would-be judged, %d spared by what is known, %d not reached, %d no deal against %d or more cheaper listings), %d deal(s) in all; %d of them go for what their listings ask, less than their average; %d ms; %s",
                touchedCount, built.n, #ids, listings, deals - crowded, judged, at - judged, over, crowded, FinderUtils.CROWD, built.deals, lowered, GetGameTimeMilliseconds() - startedMs, GSL.MemText())
            return true
        end
        built.listings, built.deals = listings, deals - crowded
        index = built
        GSL.Count("indexBuilt")
        GSL.Log("finder: index: %d item(s) of %d listing(s) in %d scan(s); %d deal(s) (%d would-be judged, %d spared by what is known, %d not reached, %d no deal against %d or more cheaper listings); averages for %d item(s) from TSC's table, %d from the guilds; %d item(s) with listings gone between scans; %d item(s) go for what their listings ask, less than their average; %d ms; %s",
            built.n, listings, #ids, built.deals, judged, at - judged, over, crowded, FinderUtils.CROWD, found.tsc, found.guild,
            (function() local n = 0 for _ in pairs(built.gone) do n = n + 1 end return n end)(), lowered, GetGameTimeMilliseconds() - startedMs, GSL.MemText())
        do
            local names, together = 0, 0
            for _, count in pairs(kinds) do
                names, together = names + 1, together + count
            end
            local unjudged = 0
            for _ in pairs(unbound) do
                unjudged = unjudged + 1
            end
            GSL.Log("finder: index: gear: %d name(s) hold %d kind(s) of theirs as one item each; the game was asked about %d name(s) for it; %d item(s) with no average had their cheapest listing kept for a kind met later; %s",
                names, together, (GSL.diagnostics.counters.gearNamesAsked or 0) - asked, unjudged, GSL.MemText())
        end
        return true
    end
end

---What the index holds of one store's deals, told as a scan's end tells them (TellScanDeals reads
---the store's scan for them where no index is held).
---@param held table the index
---@param data table Scan.Listen's "scanned": { guildId, name, kept, done }
local function TellIndexDeals(held, data)
    if GSL.state.savedVars.dealAlert ~= true or not (data.kept and data.done) then
        return
    end
    local rule, now, rows = Deals.Rule(), GetTimeStamp(), {}
    for item, row in pairs(held.deal) do
        if row.trader == data.guildId and DealsUtils.Sells(DealsUtils.Tier(held.pace[item], now), rule) then
            rows[#rows + 1] = row
        end
    end
    local text = FinderUtils.ScanDealsText(data.name, rows)
    GSL.Log("scan deals at %s (%d), off the index: %s", tostring(data.name), data.guildId, text or "none")
    scanDeals = { text = text or (tostring(data.name) .. ": no deals."), at = now }
    if text and rawget(_G, "ZO_Alert") and rawget(_G, "UI_ALERT_CATEGORY_ALERT") then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, "Guild Sales Ledger: " .. text)
    end
end

---A scan ended and was kept: the index is put right for the items of the scans that left and
---came, as a job on the queue. Whatever asks the index after it (the table's reading) waits its
---turn behind it. A listing bought or found gone meanwhile has it begin again; a second scan
---ending, the scans forgotten or the add-on pool near its end have the index let go.
---@param held table the index
---@param data table Scan.Listen's "replaced": { guildId, old, dropped }
QueueUpdate = function(held, data)
    local state = { held = held, guildId = data.guildId, touched = {} }
    -- The records that left are held until the job has read their item lists; and the scan the
    -- new one was compared with (GoneActions), where that is another: its items are the ones
    -- whose listings were just found gone.
    local leaving = {}
    if data.old then
        leaving[#leaving + 1] = data.old
    end
    if data.base and data.base ~= data.old then
        leaving[#leaving + 1] = data.base
    end
    for _, one in ipairs(data.dropped or {}) do
        leaving[#leaving + 1] = one.record
    end
    pendingUpdate = state
    GSL.Count("indexUpdatesQueued")
    Query.Enqueue({
        label = "the market's index",
        Step = function(_job, deadlineMs)
            if index ~= held or pendingUpdate ~= state then
                return true     -- let go meanwhile
            end
            if state.restart or not state.step then
                -- The items of the scans that left and of the one that came, and those a listing
                -- was bought or found of since the index was last right. Begun again, the items
                -- emptied before stay in.
                local touched = state.touched
                local function Take(record)
                    for _, itemText in ipairs(record and record.items or {}) do
                        local item = held.byText[itemText]
                        if not item then
                            -- A kind the index has not met may be gear of a name it has: that item is read again with it.
                            local gearKey = GearKeyOf(itemText)
                            item = gearKey and held.byName[gearKey] or nil
                        end
                        if item then
                            touched[item] = true
                        end
                    end
                end
                for _, record in ipairs(leaving) do
                    Take(record)
                end
                Take(Scan.Record(state.guildId))
                for item in pairs(held.adjusted or {}) do
                    touched[item] = true
                end
                if state.restart then
                    GSL.Count("indexUpdatesBegunAgain")
                end
                state.restart = false
                held.updating = true
                -- (A table's reading that waits behind this job hands its progress over: Finder.Trade.)
                state.step = IndexBuilder(Deals.Rule(), function(fraction)
                    if state.onProgress then
                        state.onProgress(fraction)
                    end
                end, { held = held, touched = touched })
            end
            local used = GSL.PoolMb()
            used = used and used >= POOL_STOP_MB and StillNoRoom(state, used) or nil
            if used then
                GSL.Log("finder: the index let go while it was put right: the add-on pool is at %.1f MB", used)
                DropIndex()
                pcall(collectgarbage, "collect")
                return true
            end
            return state.step(deadlineMs)
        end,
        Done = function(_job, dropped)
            held.updating = nil
            local whole = index == held and pendingUpdate == state and not dropped
            if pendingUpdate == state then
                pendingUpdate = nil
            end
            if not whole and index == held then
                -- Stopped mid-way, its items stand half read: no index is better than a wrong one.
                GSL.Log("finder: the index let go: its putting right did not end")
                DropIndex()
            end
            if state.tell then
                if whole then
                    TellIndexDeals(held, state.tell)
                else
                    TellScanDeals(state.tell)
                end
            end
        end,
    })
end

---What an item is worth in an order of the one table; nil where it has no such figure (it comes last).
---When an item of the index was last seen for sale: its deal's listing where it has one (the scan
---of that trader: a deal is only as good as it is fresh, and the ones worth having go within
---hours), else the newest scan that holds a listing of it.
---@param held table the index
---@param item integer
---@return integer|nil seconds since 1970
local function SeenOf(held, item)
    -- When its cheapest listing was seen: the scan of the trader that holds it (0.30.0; the
    -- user, 2026-12-06: "Seen should reflect the lowest price of the stack of whatever items the
    -- row consists of. Whenever the lowest price was seen. If the lowest-price one does not exist
    -- anymore ... the seen number shown on the stack should be the next lowest-price item,
    -- whatever its last seen time is"). The cheapest gone, the index is put right before the
    -- next reading and the next cheapest is the one (OnScans, QueueUpdate). Through 0.29.0 it
    -- was the newest scan that held any listing of the item; that stands where the cheapest
    -- one's place is not known.
    -- (And where a search at that trader showed a listing of it at that price since the scan:
    -- then. Scan.Found; found in review, 2026-12-06.)
    local trader = held.loAt[item]
    local record = trader and Scan.Record(trader) or nil
    local foundAt = record and record.foundAt
    if foundAt and record.foundLo then
        local key = string.match(held.text[item], "^[^;]*")
        local at, lowest = foundAt[key], record.foundLo[key]
        -- (At that price and no other: a sighting cheaper than the lowest is of a listing that
        -- is gone, bought or run out, and the next cheapest was not seen then. Found in review.)
        if at and lowest and at > record.at and lowest == held.lo[item] then
            return at
        end
    end
    return record and record.at or (held.seen and held.seen[item]) or nil
end

---What buying an item's cheapest listing and selling it on at what it goes for would leave, for
---one: the fee and the trader's cut off what it goes for, less the lowest price. Every item with
---both figures has it, a loss as well as a profit (the user, 2026-12-05: "there should always be
---a number there ... it's fine for there to be negative numbers ... that's how much cheaper it
---is than it should be").
---@param held table the index
---@param item integer
---@return number|nil profit for one; nil where what it goes for or its lowest price is not known
---@return integer|nil percent of the lowest price
local function ResaleOf(held, item)
    local estimate, lowest = held.est[item], held.lo[item]
    if not estimate or not lowest or lowest <= 0 then
        return nil, nil
    end
    local profit = estimate * KEEP_SHARE - lowest
    return profit, math.floor(profit / lowest * 100 + 0.5)
end

local TRADE_VALUE = {
    count = function(held, item) return held.count[item] end,
    lo = function(held, item) return held.lo[item] end,
    est = function(held, item) return held.est[item] or nil end,
    -- The gold a deal leaves (its listing's, a stack's as a whole); for an item with no deal, what one bought at the lowest would leave.
    margin = function(held, item) local deal = held.deal[item] return deal and deal.margin or (ResaleOf(held, item)) end,
    -- From the two columns beside it, for every item: the lowest price against what it goes for.
    ["return"] = function(held, item) local _profit, percent = ResaleOf(held, item) return percent end,
    -- How fast it sells, then the return of its deal: the order deals are worth having in.
    sales = function(held, item)
        local deal = held.deal[item]
        return DealsUtils.Rank(DealsUtils.Tier(held.pace and held.pace[item], GetTimeStamp()), deal and deal.margin, deal and deal.price)
    end,
    oldest = function(held, item) return held.soonest[item] end,
    total = function(held, item) return held.total[item] end,     -- no column's now; an order all the same
    seen = SeenOf,
}

---What a reading of the Market asks of an item, by its ticks and its words: made once a reading,
---for the items of the index (Finder.Trade) and for the deals a scan under way has passed
---(Finder.LiveRows). Each kind ticked in must hold and none ticked out may (FinderUtils, ticks
---of three states).
---@param spec table Finder.Trade's
---@param rule table Deals.Rule's
---@return table { wanted: table<string, boolean>, anyKind, minTier, prices, categories, notCategories, patterns }
local function TradeAsk(spec, rule)
    local wanted = {}
    local kindsIn, kindsOut = FinderUtils.SplitTicks(spec.kinds)
    for _, kind in ipairs(kindsIn) do
        wanted[kind] = true
    end
    for _, kind in ipairs(kindsOut) do
        wanted[kind] = false
    end
    return {
        wanted = wanted,
        anyKind = next(wanted) ~= nil,
        minTier = rule.minTier or 0,
        prices = spec.prices or {},
        categories = spec.categories and next(spec.categories) ~= nil and spec.categories or nil,
        notCategories = spec.notCategories and next(spec.notCategories) ~= nil and spec.notCategories or nil,
        patterns = spec.words and QueryUtils.WordPatterns(spec.words) or nil,
    }
end

---An item of the index as a row of the Market.
---@param held table the index
---@param item integer
---@param rule table Deals.Rule's
---@param now integer
---@return table row
local function TradeRow(held, item, rule, now)
    local key, quality, name = StoreUtils.ReadItem(held.text[item])
    local estimate, sold = held.est[item] or nil, held.sales[item]
    local profit, percent = ResaleOf(held, item)
    -- What may be gear and is under the highest level says its level after its name;
    -- gear of several kinds goes by its name and level (FinderUtils.GearKey).
    local gearKey = GearKeyOf(held.text[item])
    local level = gearKey and FinderUtils.RankLabel(RankOf(held.text[item])) or ""
    if level ~= "" then
        name = GSL.Fmt("%s (%s)", name, level)
    end
    return { index = item, key = key, quality = quality, name = name, level = gearKey and RankOf(held.text[item]) or nil, profit = profit, percent = percent, kinds = held.kinds[item], gear = held.kinds[item] and gearKey or nil, loAt = held.loAt[item], loStack = held.loStack and held.loStack[item] or nil, count = held.count[item], units = held.units[item], total = held.total[item], lo = held.lo[item],
        est = estimate, sales = sold, gone = held.gone[item], soonest = held.soonest[item], traders = held.traders[item], deal = held.deal[item], seen = SeenOf(held, item),
        fast = DealsUtils.Fast(sold, rule), scalp = FinderUtils.Scalp(held.count[item], estimate, sold, held.gone[item], held.soonest[item], now),
        tier = DealsUtils.Tier(held.pace and held.pace[item], now), rank = TRADE_VALUE.sales(held, item) }
end

---The one table: the items listed in the scans kept, cut by kind, price, category and name, the
---best by an order. Read from the index, which is built first where it is not held.
---@param spec table { kinds: string[], prices: string[], categories: table<string, boolean>|nil, words: string[]|nil, seenWithin: integer|nil (seconds: only what was seen for sale that lately), sort: string (a member of TRADE_SORTS), down: boolean, limit: integer }
---@param onProgress fun(fraction: number)|nil
---@param onDone fun(rows: table[], summary: table) summary: { scans, items, total (items that match), deals, built: boolean }
---@return GuildSalesLedgerJob
function Finder.Trade(spec, onProgress, onDone)
    local rule = Deals.Rule()
    local now = GetTimeStamp()
    local held = IndexHeld()
    -- The index is built in the job's first step, not here: the guilds' totals are read first
    -- where there are none yet (their job is put ahead of this one), so the index is built
    -- once, on them. Built at once after a UI load it was built twice, without them and then
    -- with them, and the second building took the add-on pool to 89.7 of 100 MB, where the
    -- game switched every add-on off (the user's logs, 2026-12-05).
    local needIndex = held == nil
    if held and held.left and not pendingUpdate and not building then
        -- A listing left a scan or came into one since the index was last right (bought, or a
        -- search no longer found it, or found one more): the items touched since are read
        -- again first, as a job ahead of this one.
        GSL.Log("finder: the index is put right before the Market is read: a listing left a scan or came into one since")
        QueueUpdate(held, {})
    end
    -- Where the index is being put right ahead of this reading, how far that is is how far this is.
    -- (Handed back when this reading is dropped: the putting right runs on, and would tell a
    -- screen that has moved on how far it is, a frame at a time.)
    -- (And how far this reading has said it is never falls: a putting right begun again, or an
    -- index let go under a reading that waited on it, starts from nothing, and the bar would
    -- run back from a half to an eighth. It stands until the second catches up. Found in
    -- review, 2026-12-06.)
    local waited, waitedOn = false, nil
    local job
    local told = 0
    local buildProgress = onProgress and function(fraction)
        if not (job and job.cancelled) then
            told = math.max(told, SHARE_BUILD * fraction)
            onProgress(told)
        end
    end or nil
    if pendingUpdate and onProgress then
        waited, waitedOn = true, pendingUpdate
        pendingUpdate.onProgress = buildProgress
    end
    local builder, builtNow, blocked = nil, false, nil
    local mine = nil    -- the building this job carries on: let go meanwhile, what it built is of the scans as they were
    if needIndex then
        Query.RefreshStatsIfOld("the market")
    end
    local ask = TradeAsk(spec, rule)
    local wanted, anyKind, minTier, prices = ask.wanted, ask.anyKind, ask.minTier, ask.prices
    local categories, notCategories, patterns = ask.categories, ask.notCategories, ask.patterns
    local valueOf = TRADE_VALUE[spec.sort] or TRADE_VALUE.margin
    local down = spec.down ~= false
    local limit = spec.limit or 1000
    local at, total = 0, 0
    local ids, scores, floor = {}, {}, nil
    -- The better of two items in the order asked for; an item with no figure comes after every one with.
    local function Better(a, b)
        local va, vb = scores[a], scores[b]
        if va ~= vb then
            if va == nil or vb == nil then
                return vb == nil
            end
            if down then
                return va > vb
            end
            return va < vb
        end
        return a < b
    end
    local function Settle()
        table.sort(ids, Better)
        for position = #ids, limit + 1, -1 do
            scores[ids[position]] = nil
            ids[position] = nil
        end
        floor = #ids >= limit and ids[#ids] or nil
    end
    local function Matches(item)
        if held.count[item] < 1 then
            return false
        end
        if patterns and not QueryUtils.ItemMatches(held.text[item], patterns) then
            return false
        end
        if spec.seenWithin and (SeenOf(held, item) or 0) < now - spec.seenWithin then
            return false
        end
        local estimate, sold = held.est[item], held.sales[item]
        if anyKind then
            -- A deal on something not known to sell as fast as asked for (the Deals: sells at least setting) is none.
            -- Before 0.24.0 an item of any kind ticked was let through; now it is of every kind ticked in.
            if wanted.deal ~= nil and wanted.deal ~= (held.deal[item] ~= nil and (minTier == 0 or DealsUtils.Tier(held.pace and held.pace[item], now) >= minTier)) then
                return false
            end
            if wanted.fast ~= nil and wanted.fast ~= DealsUtils.Fast(sold, rule) then
                return false
            end
            if wanted.scalp ~= nil and wanted.scalp ~= FinderUtils.Scalp(held.count[item], estimate, sold, held.gone[item], held.soonest[item], now) then
                return false
            end
        end
        if #prices > 0 and not FinderUtils.InBands(estimate or held.lo[item], prices) then
            return false
        end
        if categories or notCategories then
            -- Asked of the game, an item at a time and only of those that came this far.
            held.category = held.category or {}
            local category = held.category[item]
            if not category then
                local link = StoreUtils.LinkOfKey((StoreUtils.ReadItem(held.text[item])))
                category = link and Finder.CategoryOf(link) or "other"
                held.category[item] = category
            end
            if (categories and not categories[category]) or (notCategories and notCategories[category]) then
                return false
            end
        end
        return true
    end
    job = Query.Enqueue({
        label = "the market's table",
        urgent = onProgress ~= nil,     -- the screen waits on it (QueryActions)
        Step = function(_job, deadlineMs)
            if not builder and not blocked and (needIndex or at == 0) then
                -- Room in the add-on pool first: for the index where it is to be built, else for the rows.
                -- The index in hand is asked for again: a job ahead of this one may have let it go.
                held = IndexHeld()
                needIndex = held == nil
                if needIndex and collectDue and not building then
                    -- An index was let go and the collector has not come for it: before another is built on top.
                    local before, startedMs = GSL.PoolMb(), GetGameTimeMilliseconds()
                    pcall(collectgarbage, "collect")
                    pcall(collectgarbage, "collect")
                    collectDue = false
                    GSL.Count("collectionsBeforeIndex")
                    GSL.Log("finder: an index was let go before this one: the add-on pool was at %s MB, %s after two collections of %d ms together", before and string.format("%.2f", before) or "?",
                        GSL.PoolMb() and string.format("%.2f", GSL.PoolMb()) or "?", GetGameTimeMilliseconds() - startedMs)
                end
                blocked = Finder.NoRoom(needIndex and INDEX_ROOM_MB or ROWS_ROOM_MB)
                if not blocked and needIndex then
                    local signature = IndexSignature(rule)
                    if not (building and building.signature == signature) then
                        building = { signature = signature }
                        building.step = IndexBuilder(rule, function(fraction)
                            if building and building.onProgress then
                                building.onProgress(fraction)
                            end
                        end)
                    else
                        GSL.Count("indexBuildingCarriedOn")
                    end
                    building.onProgress = buildProgress
                    builder, builtNow, mine = building.step, true, building
                end
            end
            if blocked then
                return true
            end
            if builder then
                local used = GSL.PoolMb()
                used = used and used >= POOL_STOP_MB and StillNoRoom(building or {}, used) or nil
                if used then
                    -- The building took more than was reckoned with: let go of it rather than of every add-on.
                    builder, blocked = nil, used
                    DropIndex()
                    pcall(collectgarbage, "collect")
                    return true
                end
                if not builder(deadlineMs) then
                    return false
                end
                -- The builder has made what it built the index. Where the building was let go
                -- while it ran (a scan ended: its job is stepped on unless the screen drops it),
                -- that index lacks the scan that came and must not stand: these rows are read
                -- from it, and the next asking builds anew. (Found in review, 2026-12-05: with
                -- scans put right in place, such an index would have stood for hours.)
                builder, held, needIndex = nil, index, false
                if building == mine then
                    building = nil
                else
                    GSL.Count("indexBuiltStale")
                    GSL.Log("finder: the index just built is let go: a scan ended while it was built")
                    if index == held then
                        index, collectDue = nil, true
                    end
                end
            end
            for _ = 1, TRADE_PER_FRAME do
                if at >= held.n then
                    return true
                end
                at = at + 1
                if Matches(at) then
                    total = total + 1
                    scores[at] = valueOf(held, at)
                    if not floor or Better(at, floor) then
                        ids[#ids + 1] = at
                        if #ids >= 2 * limit then
                            Settle()
                        end
                    else
                        scores[at] = nil
                    end
                end
                if at % 200 == 0 then
                    if GetGameTimeMilliseconds() >= deadlineMs then
                        if onProgress then
                            local cut = at / math.max(1, held.n)
                            told = math.max(told, (builtNow or waited) and SHARE_BUILD + (1 - SHARE_BUILD) * cut or cut)
                            onProgress(told)
                        end
                        break
                    end
                    -- With a category ticked every item that came that far is asked of the game,
                    -- and a first question about an item costs add-on memory no collection gives
                    -- back: twenty thousand of them are megabytes. Stopped short of the end.
                    local used = (categories or notCategories) and GSL.PoolMb() or nil
                    if used and used >= POOL_STOP_MB then
                        blocked = used
                        return true
                    end
                end
            end
            return at >= held.n
        end,
        Done = function(_job, dropped)
            if dropped then
                if waitedOn and waitedOn.onProgress == buildProgress then
                    waitedOn.onProgress = nil
                end
                if mine and mine.onProgress == buildProgress then
                    mine.onProgress = nil
                end
                return
            end
            if blocked then
                GSL.Count("marketNoRoom")
                GSL.Log("finder: market: not read: the add-on pool is at %.1f MB, and %s needs about %d MB under the %d the game switches every add-on off at; %s", blocked,
                    needIndex and "reading the scans" or "a table of rows", needIndex and INDEX_ROOM_MB or ROWS_ROOM_MB, POOL_OFF_MB, GSL.MemText())
                onDone({}, { scans = #Finder.TraderIds(), items = 0, total = 0, deals = 0, listings = 0, noRoom = FinderUtils.NoRoomText(blocked, POOL_OFF_MB) })
                return
            end
            local doneMs = GetGameTimeMilliseconds()
            Settle()
            local rows = {}
            for position, item in ipairs(ids) do
                rows[position] = TradeRow(held, item, rule, now)
            end
            GSL.Log("finder: market: %d of %d item(s) shown (%d match) by %s%s%s%s; the index %s", #rows, held.n, total, tostring(spec.sort),
                anyKind and (", " .. FinderUtils.KindsLabel(spec.kinds)) or "", spec.words and (" for \"" .. table.concat(spec.words, " ") .. "\"") or "",
                (categories or notCategories) and ", of categories ticked" or "", builtNow and "was built for it" or GSL.Fmt("is %d s old", GetTimeStamp() - held.at))
            -- One frame's work, with the table waited on: said where it is long enough to be seen.
            if GetGameTimeMilliseconds() - doneMs >= 50 then
                GSL.Log("finder: market: its %d row(s) were ordered and made in %d ms, in one frame", #rows, GetGameTimeMilliseconds() - doneMs)
            end
            onDone(rows, { scans = held.scans, items = held.n, total = total, deals = held.deals, listings = held.listings, token = held.token })
        end,
    })
    return job
end

---What the screen says beside an item of the one table.
---@param row table Finder.Trade's
---@param bare boolean|nil without the ledger's sales lines
---@return string
function Finder.TradeDetails(row, bare)
    local link = StoreUtils.LinkOfKey(row.key)
    local cheapest = row.loAt and Scan.Record(row.loAt) or nil
    return FinderUtils.TradeDetails(row, {
        now = GetTimeStamp(),
        -- (A row a scan under way gave its lowest price to says when that listing was passed: loSeen.)
        loWhere = (cheapest or row.loSeen) and Finder.TraderPlace(row.loAt) or nil,
        loSeen = row.loSeen or (cheapest and (row.seen or cheapest.at)) or nil,
        stack = row.loStack,    -- what as many as its cheapest listing is of go for, after what one does
        salesLines = (not bare) and link and GSL.Tooltip.LinesFor(link) or nil,
        bare = bare == true,
    })
end

---A listing a scan under way has passed, taken into its item's row of the Market.
---@param row table Finder.LiveRows'
---@param listing table Scan.Live's
---@param traderId integer the trader scanned
---@param known boolean the index holds the item
local function FoldLive(row, listing, traderId, known)
    row.liveCount, row.liveUnits, row.liveTotal = row.liveCount + 1, row.liveUnits + listing.stack, row.liveTotal + listing.price
    local each = listing.price / math.max(1, listing.stack)
    if not row.lo or each <= row.lo then
        -- (Its cheapest now: seen when its page was read.)
        row.lo, row.loAt, row.loSeen, row.loStack, row.seen = each, traderId, listing.at, listing.stack, listing.at
        if not known or row.kinds then
            -- (Gear of several kinds shows the kind its cheapest listing is of.)
            local key, quality, name = StoreUtils.ReadItem(listing.text)
            row.key, row.quality = key, quality
            local level = GearKeyOf(listing.text) and RankOf(listing.text) or nil
            if known and level ~= row.level then
                -- Of another level than the row was: its name says so, and what it goes for is
                -- that level's, as its page judged it (the index's figure is the other level's).
                local label = level and FinderUtils.RankLabel(level) or ""
                row.name, row.level = label ~= "" and GSL.Fmt("%s (%s)", name, label) or name, level
                row.est = (listing.margin + listing.price) / (math.max(1, listing.stack) * KEEP_SHARE)
            end
        end
    end
    row.seen = row.seen or listing.at
    if not row.deal or not row.deal.margin or listing.margin > row.deal.margin then
        row.deal = { margin = listing.margin, price = listing.price, stack = listing.stack, trader = traderId, live = true }
    end
    if not row.est then
        -- What its page judged it by, from what it leaves (DealsUtils.Margin, the other way).
        row.est = (listing.margin + listing.price) / (math.max(1, listing.stack) * KEEP_SHARE)
    end
    row.tier = math.max(row.tier or 0, listing.tier or 0)
    row.fast = row.fast or listing.fast
end

---The deals a scan under way has passed (Scan.Live), as rows of the Market: the user,
---2026-12-06: "if it is possible, you can weave the new rows into the table ... every page,
---ultimately, if it has deals, should be feeding deals into that table". One row an item, as
---the Market has them: the item's own row off the index where the index holds it (gear of a
---name and level is one item there), with the listing taken in; a row made of the listings
---alone where it does not. Only the rows the reading's ticks and words let through, as
---Finder.Trade's Matches lets an item of the index through.
---
---Taken in: seen now; the lowest price and its place where the listing is no dearer than the
---lowest known; the deal where it leaves more than the item's deal known. Its count is left
---as the index has it (the listing may be one the trader's last scan holds: the two are not
---told apart until the scan ends and takes that scan's place), and what the item goes for is
---the index's. The scan ended, the Market is read from the scans kept and these rows go.
---@param spec table Finder.Trade's
---@param live table Scan.Live's
---@param from integer the listings up to this many were given before: rows are made of the items a listing after them is of
---@param token table|nil the index the rows in hand were read off (Finder.IndexToken, a reading's summary.token)
---@return table[]|nil rows nil: not now (the index is not the one the rows in hand were read off, or it is being put right: a row's place in it would name another item, and an item's row would come in twice). Else Finder.Trade's, each with `live` (the trader scanned), `id` (what tells its item from another: its place in the index, or its key) and `index` nil where the index does not hold the item
function Finder.LiveRows(spec, live, from, token)
    local rule, now = Deals.Rule(), GetTimeStamp()
    local ask = TradeAsk(spec, rule)
    if Finder.IndexToken() ~= token then
        return nil
    end
    local held = token and index or nil
    local rows, rowOf, textOf = {}, {}, {}
    -- The item each listing is of; rows are made only of the items a listing after `from` is of
    -- (a page's worth, not every deal of the scan so far, a page at a time).
    local ids, items, fresh = {}, {}, {}
    for position, listing in ipairs(live.listings) do
        local text = listing.text
        local item = held and held.byText[text] or nil
        if held and not item then
            -- A kind the index has not met, of gear it holds as several kinds: that item's.
            -- (Of a name it holds as one kind, whether the two are one item is the index's to
            -- find out when it is put right: until then the listing is a row of its own.)
            local gearKey = GearKeyOf(text)
            local named = gearKey and held.byName[gearKey] or nil
            item = named and held.kinds[named] and named or nil
        end
        local id = item or listing.key
        ids[position], items[position] = id, item or false
        if position > from then
            fresh[id] = true
        end
    end
    for position, listing in ipairs(live.listings) do
        local text = listing.text
        local id, item = ids[position], items[position] or nil
        local row = fresh[id] and rowOf[id] or nil
        if not fresh[id] then
            -- given before, and no listing since is of its item
        elseif not row then
            if item then
                row = TradeRow(held, item, rule, now)
                textOf[row] = held.text[item]
            else
                local key, quality, name = StoreUtils.ReadItem(text)
                local level = GearKeyOf(text) and FinderUtils.RankLabel(RankOf(text)) or ""
                if level ~= "" then
                    name = GSL.Fmt("%s (%s)", name, level)
                end
                row = { key = key, quality = quality, name = name, count = 0, units = 0, total = 0, traders = 1, tier = 0, fast = false, scalp = false }
                textOf[row] = text
            end
            row.live, row.id, row.liveCount, row.liveUnits, row.liveTotal = live.guildId, id, 0, 0, 0
            rowOf[id], rows[#rows + 1] = row, row
        end
        if row then
            FoldLive(row, listing, live.guildId, item ~= nil)
        end
    end
    local admitted = {}
    for _, row in ipairs(rows) do
        row.count, row.units, row.total = math.max(row.count or 0, row.liveCount), math.max(row.units or 0, row.liveUnits), math.max(row.total or 0, row.liveTotal)
        if row.est and row.lo and row.lo > 0 then
            row.profit = row.est * KEEP_SHARE - row.lo
            row.percent = math.floor(row.profit / row.lo * 100 + 0.5)
        end
        row.rank = DealsUtils.Rank(row.tier, row.deal.margin, row.deal.price)
        -- The reading's ticks and words, as Matches has them for an item of the index.
        local through = not (ask.patterns and not QueryUtils.ItemMatches(textOf[row], ask.patterns))
        if through and ask.anyKind then
            local wanted = ask.wanted
            through = not ((wanted.deal ~= nil and wanted.deal ~= (ask.minTier == 0 or row.tier >= ask.minTier))
                or (wanted.fast ~= nil and wanted.fast ~= (row.fast == true))
                or (wanted.scalp ~= nil and wanted.scalp ~= (row.scalp == true)))
        end
        if through and #ask.prices > 0 and not FinderUtils.InBands(row.est or row.lo, ask.prices) then
            through = false
        end
        if through and (ask.categories or ask.notCategories) then
            local link = StoreUtils.LinkOfKey(row.key)
            local category = link and Finder.CategoryOf(link) or "other"
            through = not ((ask.categories and not ask.categories[category]) or (ask.notCategories and ask.notCategories[category]))
        end
        if through then
            admitted[#admitted + 1] = row
        end
    end
    return admitted
end

---One item's listings with those a scan under way has passed of it taken in, each a row seen
---now at the trader scanned. A listing the trader's last scan holds alike (its stack, its price
---and its seller) is the same one: the row passed now stands for it.
---@param target table { key, gear: string|nil } the item whose listings are on show (Finder.Listings' spec)
---@param live table Scan.Live's
---@param rows table[] Finder.Listings' for the item; left as they are
---@param summary table that reading's; left as it is
---@return table[]|nil rows nil where the scan has passed no deal of the item
---@return table|nil summary
function Finder.LiveListings(target, live, rows, summary)
    local found = nil
    for _, listing in ipairs(live.listings) do
        if listing.key == target.key or (target.gear and GearKeyOf(listing.text) == target.gear) then
            found = found or {}
            found[#found + 1] = listing
        end
    end
    if not found then
        return nil, nil
    end
    local last = Scan.Record(live.guildId)
    local out, taken, traders, here = {}, {}, {}, false
    for _, row in ipairs(rows) do
        local same = false
        if row.trader == live.guildId then
            local sellerName = last and last.sellers[row.seller] or nil
            for position, listing in ipairs(found) do
                if not taken[position] and listing.stack == row.stack and listing.price == row.price and (not listing.seller or not sellerName or listing.seller == sellerName) then
                    taken[position], same = true, true
                    break
                end
            end
        end
        if not same then
            out[#out + 1] = row
            traders[row.trader] = true
        end
    end
    local item = summary.item or {}
    local floor = DealsUtils.Floor(item.guildSales, Deals.Rule())
    local lo, deals = item.lo, 0
    for _, listing in ipairs(found) do
        local key, quality, name = StoreUtils.ReadItem(listing.text)
        -- Set against what the item goes for as the rows beside it are; with no figure for it, as its page judged it.
        -- (Gear of another level than the figure is of: as its page judged it.)
        local sameLevel = not (target.gear and item.rank) or RankOf(listing.text) == item.rank
        local margin = sameLevel and item.average and DealsUtils.Margin(listing.price, listing.stack, item.average, KEEP_SHARE) or listing.margin
        out[#out + 1] = { trader = live.guildId, key = key, quality = quality, name = name, stack = listing.stack, price = listing.price, expiry = listing.expiry,
            sellerName = listing.seller, seenAt = listing.at, margin = margin, deal = margin >= floor, live = true }
        here = true
        local each = listing.price / math.max(1, listing.stack)
        if not lo or each < lo then
            lo = each
        end
    end
    traders[live.guildId] = here or traders[live.guildId]
    local count = 0
    for _ in pairs(traders) do
        count = count + 1
    end
    for _, row in ipairs(out) do
        if row.deal == true then
            deals = deals + 1
        end
    end
    local itemNow = {}
    for name, value in pairs(item) do
        itemNow[name] = value
    end
    itemNow.traders, itemNow.lo, itemNow.deals = count, lo, deals
    itemNow.median = itemNow.median or lo
    local summaryNow = {}
    for name, value in pairs(summary) do
        summaryNow[name] = value
    end
    summaryNow.item, summaryNow.total = itemNow, (summary.total or #rows) + (#out - #rows)
    return out, summaryNow
end

---An item of the index goes by the text a scan keeps of it: its key, quality and name as a
---trader's row shows it (ScanActions' ItemName), made here the same way from a link.
---@param itemLink string
---@return string|nil
function Finder.TextOfLink(itemLink)
    local key = StoreUtils.KeyOfLink(itemLink)
    if not key then
        return nil
    end
    return StoreUtils.ItemText(key, GetItemLinkDisplayQuality(itemLink), zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(itemLink)))
end

---The gear an item is a kind of, where the Market's index stands and holds it as gear of several
---kinds: for its listings from outside the Market (a trader's row), every kind's as its tooltip has them.
---@param itemLink string
---@return string|nil gear FinderUtils.GearKey's
function Finder.GearOfLink(itemLink)
    local held = IndexHeld()
    local text = held and Finder.TextOfLink(itemLink) or nil
    local gearKey = text and GearKeyOf(text) or nil
    local item = gearKey and held.byName[gearKey] or nil
    return item and held.kinds[item] and gearKey or nil
end

---What the Market says an item goes for where that is another figure than the item's own
---averages, for whoever judges a listing outside the Market (a trader's search results): what
---its listings ask ("listed"), or, for gear of several kinds, the lowest average of any kind of
---it ("gear": the Market holds them one item). The index as it stands, with no look at its age
---or its rule: a page of a hundred rows asks a hundred times.
---@param itemText string Finder.TextOfLink's
---@return number|nil goes nil where the item's own averages are the Market's figure too, or it has none
---@return string|nil whose "listed" or "gear"
function Finder.GoesFor(itemText)
    local held = index
    local item = held and not held.updating and held.byText[itemText] or nil
    local goes, own = nil, true
    if item and held.count[item] > 0 then
        goes, own = GoesAt(held, item, itemText)
    end
    if not goes then
        return nil, nil
    elseif own and held.avg and held.avg[item] then
        return goes, "listed"
    elseif held.kinds[item] then
        return goes, "gear"
    end
    return nil, nil
end

---What the scans kept hold of an item, for its tooltip: read from the index where it stands (it
---is built for the Market table, not for a tooltip), so the lines are there once the Market has
---been opened since the last scan.
---@param itemLink string
---@param fair number|nil what the item goes for, as its tooltip has it (by its link)
---@param stack integer|nil how many the tooltip is of
---@return string[]|nil FinderUtils.ItemWords'; nil where the index is not in hand or lists none of it
function Finder.TooltipLines(itemLink, fair, stack)
    local held = IndexHeld()
    -- While it is put right its items stand half read.
    local text = held and not held.updating and Finder.TextOfLink(itemLink) or nil
    if not text then
        return nil
    end
    local item = held.byText[text]
    if not item or held.count[item] < 1 then
        GSL.Count("tooltipNotInScans")
        return nil
    end
    GSL.Count("tooltipInScans")
    local loAt = held.loAt[item]
    local cheapest = loAt and Scan.Record(loAt) or nil
    return FinderUtils.ItemWords({ count = held.count[item], lo = held.lo[item] }, {
        now = GetTimeStamp(),
        stack = stack,
        -- What the Market says it goes for, where that is less than the tooltip's own figure:
        -- gear of several kinds is one item here as in the Market (its listings are every
        -- kind's, and it goes for the lowest average of them, not this kind's own), and what a
        -- crowd of listings asks is what any item goes for (IndexBuilder).
        -- (Gear's figure is its level's: GoesAt.)
        fair = (held.kinds[item] or (held.avg and held.avg[item])) and (GoesAt(held, item, text)) or fair,
        loWhere = cheapest and Finder.TraderPlace(loAt) or nil,
        loSeen = cheapest and SeenOf(held, item) or nil,
    })
end

---@return table|nil the index as it stands, for a look at it (tests, the status)
function Finder.IndexHeld()
    return IndexHeld()
end

---What tells one building of the index from another: a reading's rows name their items by their
---place in the index it was read off (row.index), which means nothing in another building. It is
---a reading's summary.token. (A thing of its own and not the index: what keeps it keeps no index.)
---@return table|nil nil where no index stands, or it is being put right
function Finder.IndexToken()
    local held = IndexHeld()
    return held and not held.updating and held.token or nil
end

---The listings of a name, best by an order; or every listing of one item (spec.key), each set
---against what the item goes for (FinderUtils.JudgeListed).
---Gear of one name is one item (FinderUtils.GearName): with spec.gear, its name, the listings are
---of every kind of it, each a row of its own kind, set against the lowest average of them all.
---@param spec table { traderId: integer|nil, words: string[]|nil, key: string|nil, gear: string|nil, sort: string, limit: integer }
---@param onProgress fun(fraction: number)|nil
---@param onDone fun(rows: table[], summary: table) summary: { scans, total, item: JudgeListed's where spec.key is set }
---@return GuildSalesLedgerJob
function Finder.Listings(spec, onProgress, onDone)
    local ids = {}
    for _, guildId in ipairs(Finder.TraderIds()) do
        if not spec.traderId or guildId == spec.traderId then
            ids[#ids + 1] = guildId
        end
    end
    local now = GetTimeStamp()
    local startedMs = GetGameTimeMilliseconds()
    local totalBlocks = TotalBlocks(ids)
    local cursor = QueryUtils.NewCursor(ids, now)
    local top = QueryUtils.NewTop(spec.limit)
    local rankOf = FinderUtils.ListingRank(spec.sort)
    local allowed = {}      -- trader -> the items of its scan whose name holds every word; false without a search
    -- Where the item asked for is a set piece under the ledger's one key for it (a row of the
    -- ledger): its name, to find every trait and quality of it in the scans. Before 0.20.1
    -- Where Listed found none of them from such a row.
    local pieceName = nil
    if spec.key then
        local link = StoreUtils.LinkOfKey(spec.key)
        local pieceKey, _itemId, piece = nil, nil, false
        if link then
            pieceKey, _itemId, piece = GSL.Item.KeyOfLink(link)
        end
        if piece and pieceKey == spec.key then
            pieceName = GSL.Item.NameOfLink(link)
        end
    end
    return Query.Enqueue({
        label = "listings in scans",
        urgent = onProgress ~= nil,     -- the screen waits on it (QueryActions)
        Step = function(_job, deadlineMs)
            for _ = 1, BLOCKS_PER_FRAME do
                local traderId, block = QueryUtils.NextBlock(cursor, Scan.Record)
                if not traderId then
                    return true
                end
                local set = allowed[traderId]
                if set == nil then
                    if spec.key and spec.gear then
                        set = FinderUtils.ItemsOfGearName(Scan.Record(traderId).items, spec.gear, RankOf)
                    elseif spec.key and pieceName then
                        -- A set piece as the ledger holds it: a scan keeps it under each trait's own
                        -- key, so its places are found by name, as the listing price finds them.
                        set = {}
                        for _, position in ipairs(GSL.Market.ScanPositions(Scan.Record(traderId).items, spec.key, pieceName)) do
                            set[position] = true
                        end
                    elseif spec.key then
                        set = FinderUtils.ItemsOfKey(Scan.Record(traderId).items, spec.key)
                    else
                        set = spec.words and (QueryUtils.MatchingItems(Scan.Record(traderId).items, spec.words)) or false
                    end
                    allowed[traderId] = set
                end
                -- A listing has a sale's form: its expiry where a sale has its time, so "since now" is "still for sale".
                QueryUtils.AddSalesBlock(top, block, traderId, now, rankOf, nil, set or nil)
                if GetGameTimeMilliseconds() >= deadlineMs then
                    break
                end
            end
            if onProgress then
                onProgress(totalBlocks > 0 and math.min(1, cursor.read / totalBlocks) or 1)
            end
            return false
        end,
        Done = function(_job, dropped)
            if dropped then
                return
            end
            local rows = {}
            for _, sale in ipairs(QueryUtils.SettleTop(top)) do
                rows[#rows + 1] = RowOf(sale)
            end
            local summary = { scans = #ids, total = top.total }
            if spec.key then
                -- The player's own listings of the item: shown, and marked for JudgeListed.
                local me, mine = GetDisplayName(), {}
                for _, row in ipairs(rows) do
                    if mine[row.trader] == nil then
                        local record = Scan.Record(row.trader)
                        mine[row.trader] = record and MarketUtils.SellerPosition(record.sellers, me) or 0
                    end
                    row.own = mine[row.trader] > 0 and row.seller == mine[row.trader] or nil
                end
                local link = StoreUtils.LinkOfKey(spec.key)
                local guild, guildSales, tsc = nil, 0, nil
                if link then
                    guild, guildSales = Query.GuildAverage(link)
                    tsc = GSL.Tooltip.TscPrice(link)
                end
                if spec.gear then
                    -- As the Market's row has it: TSC's lowest average for any kind of the gear
                    -- of the level asked for (spec.key's). The listings of that level are set
                    -- against it; those of another level each against their own level's figure
                    -- as the index has it, and against none where it has none.
                    local held = IndexHeld()
                    local item = held and held.byName[spec.gear]
                    local own = RankOf(spec.key)
                    local low = item and held.rankTsc and held.rankTsc[item * RANK_SPAN + own] or nil
                    if low and (not tsc or low < tsc) then
                        tsc = low
                    end
                    local same, others, traders, count = {}, {}, {}, 0
                    for _, row in ipairs(rows) do
                        local rank = RankOf(row.key)
                        if rank == own then
                            same[#same + 1] = row
                        else
                            others[rank] = others[rank] or {}
                            table.insert(others[rank], row)
                        end
                        if not traders[row.trader] then
                            traders[row.trader], count = true, count + 1
                        end
                    end
                    local judged = FinderUtils.JudgeListed(same, tsc, guild, guildSales, KEEP_SHARE, Deals.Rule())
                    for rank, group in pairs(others) do
                        local figure = item and held.rankEst and held.rankEst[item * RANK_SPAN + rank] or nil
                        local other = FinderUtils.JudgeListed(group, figure, nil, 0, KEEP_SHARE, Deals.Rule())
                        judged.deals = judged.deals + other.deals
                        if other.lo and (not judged.lo or other.lo < judged.lo) then
                            judged.lo = other.lo
                        end
                    end
                    judged.traders, judged.rank, judged.median = count, own, judged.median or judged.lo
                    summary.item = judged
                else
                    summary.item = FinderUtils.JudgeListed(rows, tsc, guild, guildSales, KEEP_SHARE, Deals.Rule())
                end
            end
            GSL.Log("finder: %d of %d listing(s) in %d scan(s)%s; %d ms; %s", #rows, top.total, #ids,
                spec.key and GSL.Fmt(" of the item %s, at %d trader(s), %d of them a deal", spec.key, summary.item.traders, summary.item.deals)
                    or spec.words and (" for \"" .. table.concat(spec.words, " ") .. "\"") or "",
                GetGameTimeMilliseconds() - startedMs, GSL.MemText())
            Finder.Keep("listings", spec, rows, summary)
            onDone(rows, summary)
        end,
    })
end

---The market: one row per item over every scan, for the items whose listings average a price for
---one inside a band. Two passes over the scans: the first gives a row to every item with a
---listing inside the band, the second counts every listing of those items, trader by trader. So
---the reading holds rows for the band's items only, however many items the scans list.
---@param spec table { lo: number, hi: number|nil }
---@param onProgress fun(fraction: number)|nil
---@param onDone fun(rows: table[], summary: table) summary: { scans, listings, over }
---@return GuildSalesLedgerJob
function Finder.Market(spec, onProgress, onDone)
    local ids = Finder.TraderIds()
    local now = GetTimeStamp()
    local startedMs = GetGameTimeMilliseconds()
    local totalBlocks = TotalBlocks(ids)
    local cursor = QueryUtils.NewCursor(ids, now)
    local byText, rows = {}, {}
    local pass, over, listings = 1, 0, 0
    local current, items, byPosition = nil, nil, nil     -- the scan being read, and in the second pass its items' rows
    local inBand, sorted = nil, 0                        -- after the passes: the band's rows, and how many have their category
    return Query.Enqueue({
        label = "market in scans",
        urgent = onProgress ~= nil,     -- the screen waits on it (QueryActions)
        Step = function(_job, deadlineMs)
            if inBand then
                -- A row's category is asked of the game (kept by item id for the UI load): a few a frame.
                for _ = 1, JUDGED_PER_FRAME do
                    if sorted >= #inBand then
                        return true
                    end
                    sorted = sorted + 1
                    local row = inBand[sorted]
                    local link = StoreUtils.LinkOfKey(row.key)
                    row.category = link and Finder.CategoryOf(link) or "other"
                    if GetGameTimeMilliseconds() >= deadlineMs then
                        break
                    end
                end
                return sorted >= #inBand
            end
            for _ = 1, BLOCKS_PER_FRAME do
                local traderId, block = QueryUtils.NextBlock(cursor, Scan.Record)
                if not traderId then
                    if pass == 2 then
                        inBand = FinderUtils.MarketRows(rows, spec.lo, spec.hi)
                        return false
                    end
                    pass, cursor, current = 2, QueryUtils.NewCursor(ids, now), nil
                    return false
                end
                if traderId ~= current then
                    current, items, byPosition = traderId, Scan.Record(traderId).items, {}
                end
                if pass == 1 then
                    over = over + FinderUtils.MarkMarket(byText, rows, block, items, now, spec.lo, spec.hi, FinderUtils.MAX_MARKET_ITEMS)
                else
                    listings = listings + FinderUtils.AddMarketBlock(byText, byPosition, block, items, traderId, now)
                end
                if GetGameTimeMilliseconds() >= deadlineMs then
                    break
                end
            end
            if onProgress then
                onProgress(totalBlocks > 0 and math.min(1, (cursor.read + (pass - 1) * totalBlocks) / (2 * totalBlocks)) or 1)
            end
            return false
        end,
        Done = function(_job, dropped)
            if dropped then
                return
            end
            GSL.Log("finder: market: %d item(s) average %s gold for one or more%s, of %d with a listing there; %d listing(s) of theirs in %d scan(s)%s; %d ms; %s", #inBand, QueryUtils.Number(spec.lo),
                spec.hi and (" and under " .. QueryUtils.Number(spec.hi)) or "", #rows, listings, #ids, over > 0 and GSL.Fmt("; the reading was full, %d listing(s) of further items left out", over) or "",
                GetGameTimeMilliseconds() - startedMs, GSL.MemText())
            local summary = { scans = #ids, listings = listings, over = over }
            Finder.Keep("market", spec, inBand, summary)
            onDone(inBand, summary)
        end,
    })
end

-- ---------------------------------------------------------------- one row

---What the screen says beside an item's row on the market list. The game is asked about the item: the cursor is on it.
---@param row table
---@param bare boolean|nil without the ledger's sales lines: the item's own tooltip, shown beside it, has them
---@return string
function Finder.MarketDetails(row, bare)
    local traders = {}
    for traderId, at in pairs(row.at) do
        traders[#traders + 1] = { name = Finder.TraderLabel(traderId), count = at.count, units = at.units, lo = at.lo }
    end
    table.sort(traders, function(a, b)
        if a.lo ~= b.lo then
            return a.lo < b.lo
        end
        return a.name < b.name
    end)
    local link = StoreUtils.LinkOfKey(row.key)
    return FinderUtils.MarketDetails(row, {
        traders = traders,
        scans = (Finder.Summary(nil)),
        tsc = link and GSL.Tooltip.TscPrice(link) or nil,
        salesLines = (not bare) and link and GSL.Tooltip.LinesFor(link) or nil,
        bare = bare == true,
    })
end

---What the screen says beside a row. The game is asked about the row's item: the cursor is on it.
---@param row table
---@param now integer
---@param bare boolean|nil without the ledger's sales lines: the item's own tooltip, shown beside it, has them
---@return string
function Finder.Details(row, now, bare)
    -- (A row a scan under way gave, Finder.LiveListings: its seller's name and when it was passed are its own.)
    local record = RecordOf(row.trader)
    local sellerName = row.sellerName or (record and record.sellers[row.seller]) or nil
    local _margin, marginTsc, marginGuild, tsc, guild, guildSales = Judge(row)
    local link = StoreUtils.LinkOfKey(row.key)
    return FinderUtils.Details(row, {
        traderName = Finder.TraderName(row.trader),
        traderWhere = record and record.where or nil,
        scannedAt = row.seenAt or (record and record.at) or now,
        sellerName = sellerName,
        mine = sellerName ~= nil and sellerName == GetDisplayName(),
        fair = link and GSL.Tooltip.FairPrice(link) or nil,
        tsc = tsc,
        guild = guild,
        guildSales = guildSales,
        marginTsc = marginTsc,
        marginGuild = marginGuild,
        threshold = Deals.Threshold(),
        salesLines = (not bare) and link and GSL.Tooltip.LinesFor(link) or nil,
    }, now)
end

---Where the ledger holds a row's item, for the list of its sales.
---@param row table
---@return integer|nil position the one last sold, where the ledger holds the item at several
function Finder.LedgerItem(row)
    local link = StoreUtils.LinkOfKey(row.key)
    local positions = link and Query.Positions(link)
    if not positions then
        return nil
    end
    local totals = Query.Stats()
    local best = positions[1]
    for _, position in ipairs(positions) do
        if totals and (totals.last[position] or 0) > (totals.last[best] or 0) then
            best = position
        end
    end
    return best
end

---The listings of an item that went between scans, as rows of its sales (the user, 2026-12-05:
---"if we update a scan and the item is no longer there, that it's considered a sale ... it should
---definitely show up in the sold listings. When I look at the sales for the item, it should show
---that that one sold for super, super cheap"). A row is a sale's ({ item, quantity, price, time,
---own, guild }) with no ledger item, the trader in the guild's place, and `gone` (GoneUtils'
---KIND): what was seen, a purchase of the player's and a listing put up anew included, each said
---as what it is. The stores of the player's own guilds are left out: their sales are in the
---ledger exactly. No average takes these rows in.
---@param target table { key: string, quality: integer, name: string, gear: string|nil the name, where the item is gear of several kinds }
---@param since integer
---@param onDone fun(rows: table[])
---@return GuildSalesLedgerJob
function Finder.GoneSales(target, since, onDone)
    local keys = { [target.key] = true }
    -- Gear of one name: every kind the index has met of it (a walk over the index's items, in
    -- the job's first step and not in the button's press).
    local function GearKeys()
        local held = IndexHeld()
        local item = held and target.gear and held.byName[target.gear] or nil
        if item and held.kinds[item] then
            for itemText, of in pairs(held.byText) do
                if of == item then
                    keys[string.match(itemText, "^[^;]*")] = true
                end
            end
        end
    end
    local keyed = false
    local own = {}
    for _, guildId in ipairs(GSL.Store.GuildIds()) do
        own[guildId] = true
    end
    local traderIds = GSL.Gone.GuildIds()
    local at, blockAt, rows, read = 1, 1, {}, 0
    local startedMs = GetGameTimeMilliseconds()
    return Query.Enqueue({
        label = "an item's listings gone",
        urgent = true,      -- the screen waits on it (QueryActions)
        Step = function(_job, deadlineMs)
            if not keyed then
                keyed = true
                GearKeys()
            end
            while at <= #traderIds do
                local traderId = traderIds[at]
                local record = not own[traderId] and GSL.Gone.Record(traderId) or nil
                local blocks = record and record.blocks or {}
                while blockAt <= #blocks do
                    -- Only a block that holds the item is taken apart (GoneUtils.Holds): the
                    -- others would be 13.7 MB of garbage a pass at a full store, with the pool
                    -- at a trader a few MB under its limit.
                    local block = blocks[blockAt]
                    if GSL.GoneUtils.Holds(block, keys) then
                        GSL.GoneUtils.Each(block, function(key, stack, price, goneAt, kind, windowHours, leftHours)
                            read = read + 1
                            if keys[key] and goneAt >= since then
                                -- The trader by the name its listings were kept under: its scan may be kept no longer.
                                local traderName = Scan.Record(traderId) and Finder.TraderName(traderId) or record.name
                                if not traderName or traderName == "" then
                                    traderName = Finder.TraderName(traderId)
                                end
                                rows[#rows + 1] = { false, stack, price, goneAt, 0, traderId, gone = kind, key = key, quality = target.quality, name = target.name,
                                    windowHours = windowHours, leftHours = leftHours, traderName = traderName }
                            end
                        end)
                    end
                    blockAt = blockAt + 1
                    if GetGameTimeMilliseconds() >= deadlineMs then
                        return false
                    end
                end
                at, blockAt = at + 1, 1
            end
            return true
        end,
        Done = function(_job, dropped)
            if dropped then
                return
            end
            GSL.Log("finder: %d listing(s) of %s gone between scans, of %d taken apart at %d trader(s); %d ms; %s", #rows, tostring(target.key), read, #traderIds, GetGameTimeMilliseconds() - startedMs, GSL.MemText())
            onDone(rows)
        end,
    })
end

---Forget the categories asked for (tests).
---The listings kept as gone between scans changed by other hands than a scan's end (old ones
---dropped, the store made to fit, all forgotten): the index's counts of them and how fast its
---items sell are of what was there before.
---@param why string for the log
function Finder.GoneChanged(why)
    if index or building then
        GSL.Log("finder: the index let go: the listings gone between scans changed (%s)", tostring(why))
        DropIndex()
    end
end

function Finder.Reset()
    categoryOf, categoriesKept, byItemType, byFilterType = {}, 0, nil, nil
    ownQuality, ownQualityKept = {}, 0
    gearNames, gearNamesKept, gearNamesUnasked = {}, 0, {}
    kept, index, building, pendingUpdate, collectDue = {}, nil, nil, nil, false
end

GSL.Finder = Finder
