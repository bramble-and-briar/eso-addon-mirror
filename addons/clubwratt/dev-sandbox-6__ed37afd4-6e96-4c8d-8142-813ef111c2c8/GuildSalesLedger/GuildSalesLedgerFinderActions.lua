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
local Answers = GSL.Answers     -- the game's answers of earlier UI loads (the lean-memory plan, P1)
local Tsc = GSL.Tsc             -- TSC's averages, from its own table or the Ledger's copy (P3)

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
-- From the lean-memory plan's P1 the same is saved with the game's answers (ItemActions saves an
-- item's own quality and its piece as they are asked), so a UI load begins with what the judgings
-- of earlier ones learned: read into the table once, at the first estimate (SeedOwn).
local ownSeeded = false

---The items saved as going for their own quality and as no set piece, taken into the table the
---estimates read: once a UI load.
local function SeedOwn()
    if ownSeeded then
        return
    end
    ownSeeded = true
    Answers.EachOwn(function(itemId)
        if not ownQuality[itemId] and ownQualityKept < OWN_QUALITY_KEPT then
            ownQuality[itemId] = true
            ownQualityKept = ownQualityKept + 1
        end
    end)
end

---@param itemId integer
---@return boolean the estimates know the item to go for its own quality (tests, the log)
function Finder.KnowsOwn(itemId)
    SeedOwn()
    return ownQuality[itemId] == true
end

-- Names two or more items of the scans share (FinderUtils.GearName), and what the game said of
-- them: true where it is gear and no companion's, so every kind of it is one item of the index;
-- false where each is its own (a glyph in two qualities). Kept for the UI load: the game is
-- asked once a name.
local gearNames, gearNamesKept = {}, 0
local gearNamesUnasked = {}     -- the names among them not asked about for want of room: each its own for the UI load
local GEAR_NAMES_KEPT = 10000
local GEAR_ASK_ROOM_MB = 1      -- the add-on pool's room left before a building's stop under which no name is asked about
local POOL_STOP_MB = 87     -- a building under way is let go of here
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
-- One item's read (Finder.ReadItem; 2026-12-06, part C), kept for the item last asked about: { text, atMs, revision, scans, result }.
-- Let go whenever the scans change (OnScans) and with everything else (Finder.Reset).
local readKept = nil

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
---@return string the trader as a list names it: "Mournhold - Kiosk Kings", the place being where its trader stands this week (Finder.TraderWhere)
function Finder.TraderLabel(traderId)
    return ScanUtils.Label(Finder.TraderName(traderId), Finder.TraderWhere(traderId))
end

---@param traderId integer
---@return string[] the trader as a tooltip's lines: "Mournhold", and under it "Kiosk Kings" (ScanUtils.PlaceLines; one line through 0.31.0)
function Finder.TraderPlace(traderId)
    return ScanUtils.PlaceLines(Finder.TraderName(traderId), Finder.TraderWhere(traderId))
end

---Where a trader stands this week, asked of Smart Trader now (GSL.Place), by the guild's id and
---then by the name its scan holds. Through 0.32.0 it was where the player stood when the scan
---began (the scan's `where`), which at a banker was the banker's city: the user, 2026-12-06: "we
---shouldn't be storing the city that we found a listing in (because that changes every week)".
---A place a scan kept then is not read.
---@param traderId integer
---@return string|nil "Mournhold, Deshaan"; nil where Smart Trader does not know it
function Finder.TraderWhere(traderId)
    local record = RecordOf(traderId)
    return GSL.Place.Of(traderId, record and record.name or nil)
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

---A scan of a whole store has ended, its pages judged (Market during a scan): what deals that store
---holds goes in the log and on the Status row. Through 0.35.2 an alert said it too, under the setting
---Deals after a scan; both went in gsl-quiet (the owner, 2026-12-06 about 23:20: "We can
---probably get rid of those alerts at the top of the screen"). That setting, saved, is never read.
---@param data table { guildId, name, kept, done }
local function TellScanDeals(data)
    if not GSL.Fixed.scanMarket or not (data.kept and data.done) then     -- (the lean pass, 2026-12-07: Market during a scan is fixed, GSL.Fixed; through 0.37.4 the saved key)
        return
    end
    local spec = Deals.Rule()
    spec.traderId = data.guildId
    Finder.Deals(spec, nil, GSL.Guard("ScanDeals", function(rows)
        local text = FinderUtils.ScanDealsText(data.name, rows)
        GSL.Log("scan deals at %s (%d): %s", tostring(data.name), data.guildId, text or "none")
        scanDeals = { text = text or (tostring(data.name) .. ": no deals."), at = GetTimeStamp() }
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

local IndexHeld    -- below, with the index

---The index and a building of it are let go; the next building collects first.
local function DropIndex()
    if index or building then
        collectDue = true
    end
    index, building, pendingUpdate = nil, nil, nil
end

-- ---------------------------------------------------------------- a reading that throws (gsl-hard, 2026-12-07)
-- The owner, 2026-12-07 about 01:15: "i updated and the market is taking a long time to read trader scans,
-- seems frozen tbh." On his console every building of the index threw (0.36.0 to 0.37.0, GuildSpread), the
-- next reading carried on the half-made building and threw on its half-made item, and the table said it
-- was reading the trader scans for good: a thrown step ended its job with no word to the screen. Now what
-- was built is let go whole and the reading made once more from the first item; a second throw in a row
-- stops it: the table says so in one line, and nothing is tried again until a scan changes or a UI load.
-- (Kept on the module's table, not in a local: the closures of this file stand near Lua's 60 upvalues.)
Finder.failed = nil     -- { n = readings that threw in a row, error = the last one's words, stopped = true from the second }

---A step of the Market's reading threw.
---@param err string what it raised
---@return string|nil text the empty table's line where the Market stops trying; nil: try once more
function Finder.BuildThrew(err)
    DropIndex()
    local failed = Finder.failed or { n = 0 }
    failed.n, failed.error = failed.n + 1, tostring(err)
    Finder.failed = failed
    if failed.n < 2 then
        GSL.Log("finder: market: its reading threw: what it built is let go whole, and it is read once more from the first item")
        return nil
    end
    failed.stopped = true
    GSL.Log("finder: market: not built: its reading threw %d times in a row, the last: %s; tried again when a scan changes or after a UI reload", failed.n, failed.error)
    return FinderUtils.UNBUILT_TEXT
end

---@return string|nil the empty table's line, where the Market has stopped trying
function Finder.Unbuilt()
    return Finder.failed and Finder.failed.stopped and FinderUtils.UNBUILT_TEXT or nil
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

-- ---------------------------------------------------------------- a judging waits for a view (the lean-memory plan, P2)
--
-- Judging a would-be deal in full asks the game about its item: is it a piece of a set collection
-- (the guilds' average is kept under the piece), does it go for its own quality. A first question
-- about an item costs add-on memory no collection gives back, and through 0.33.0 a building judged
-- up to MAX_JUDGED would-be deals, most of them of rows no view showed (the owner's log: 1,500
-- judged a building; the memory review's F4). From P1 those two answers are saved (ItemActions,
-- AnswersActions), so:
--   a judging whose item's answers are saved asks the game nothing, and is made at the building as
--     before (KnownToJudge);
--   a judging that would ask waits: the item is noted in the index (`wait[item]` = the listing's
--     key) and its row has no deal yet. The Deals tick lets it through as the would-be deal it is by
--     the averages. A reading of the Market asks the game about the waiting items among the rows it
--     shows, at most JUDGE.asks a reading, has those items put right (the index's own putting
--     right, which judges them: their answers are known now) and is made again: up to JUDGE.rounds
--     times, since a would-be deal that is none when judged leaves the rows and the next comes in.
--     What still waits among the items a reading let through is counted (`unjudged`, in the
--     reading's summary; nothing on screen shows it);
--   a scan's end judges the scanned store's would-be deals as before where the Market during a
--     scan is on (QueueUpdate's `askTrader`): the log's `scan deals at` line and the Status row's
--     Deals at the last store scanned are a view of them. Through 0.35.2 the alert of a scan's deals
--     (its setting, Deals after a scan) gated it; that alert and its setting went in gsl-quiet.
-- So the game is asked about the rows a view shows and no others, once ever an item.
local JUDGE = { asks = 300, rounds = 4 }
Finder.JUDGE = JUDGE    -- (tests narrow it)
-- [item id] = true: asked for a judging this UI load. Its answers may not be definite (the game
-- failed, or does not know the item) and so not saved: it is judged with what the game said, and
-- not asked again before the next UI load.
local askedToJudge, askedToJudgeKept = {}, 0
local ASKED_TO_JUDGE_KEPT = 5000

---@param key string a listing's item key
---@return boolean known judging it asks the game nothing: its item's answers are saved, or were asked for this UI load
local function KnownToJudge(key)
    local itemId = StoreUtils.ItemNumbers(key)
    if not itemId then
        return true
    end
    return askedToJudge[itemId] == true or (Answers.Piece(itemId) ~= nil and Answers.Own(itemId) ~= nil)
end

---Ask the game what a judging of a listing's item needs to know: ItemActions saves what it says for certain.
---@param key string
local function AskToJudge(key)
    local itemId = StoreUtils.ItemNumbers(key)
    local link = StoreUtils.LinkOfKey(key)
    if not (itemId and link) then
        return
    end
    pcall(GSL.Item.IsPiece, link)
    pcall(GSL.Item.OwnQuality, link)
    GSL.Count("judgingsAsked")
    if askedToJudgeKept >= ASKED_TO_JUDGE_KEPT then
        askedToJudge, askedToJudgeKept = {}, 0
    end
    if not askedToJudge[itemId] then
        askedToJudge[itemId] = true
        askedToJudgeKept = askedToJudgeKept + 1
    end
end

Finder.AskToJudge = AskToJudge   -- (tests ask as a view does)

---The key a view asks about for a shown would-be deal the bound left unjudged (no wait's key is noted for
---it): its own text's, where judging it would ask the game. Asked in the same round as the waiting ones,
---it is judged when that round has it put right; through 0.36.2 that putting right only noted it waiting,
---and a second round asked (the review of 0.35.0, N1).
---@param held table the index
---@param item integer
---@return string|nil key
local function KeyLeftToAsk(held, item)
    local key = StoreUtils.KeyOfItem(held.text[item])
    return key and not KnownToJudge(key) and key or nil
end

---@return integer how many items of the index held, or groups of the store (release (b)), have a judging that waits for a
---view (tests, the log; the store's walk reads every record's `wait`)
function Finder.Waiting()
    local held, n = index, 0
    if not held then
        local v = Finder.Readable()
        for g = 1, v and v.isStore and v.n or 0 do
            if v.wait[g] ~= nil then
                n = n + 1
            end
        end
        return n
    end
    for _ in pairs(held and held.wait or {}) do
        n = n + 1
    end
    return n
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
        -- Saved from an earlier UI load (AnswersActions; the lean-memory plan, P1): the game is not asked.
        rank = Answers.Rank(code)
        if rank == nil then
            local link = StoreUtils.LinkOfKey(StoreUtils.KeyOfItem(itemText) or "")
            local askLevel, askChampion = rawget(_G, "GetItemLinkRequiredLevel"), rawget(_G, "GetItemLinkRequiredChampionPoints")
            local okLevel, level = pcall(function() return link and type(askLevel) == "function" and askLevel(link) or 0 end)
            local okChampion, champion = pcall(function() return link and type(askChampion) == "function" and askChampion(link) or 0 end)
            rank = FinderUtils.Rank(okLevel and level or 0, okChampion and champion or 0)
            GSL.Count("levelCodesAsked")
            -- Saved where both questions were there to ask and answered (a rank of 0, the game not saying, never is).
            if link and type(askLevel) == "function" and type(askChampion) == "function" and okLevel and okChampion then
                Answers.SetRank(code, rank)
            end
        end
        levelRanks[code] = rank
    end
    return rank
end
Finder.RankOf = RankOf

---Gear of a name is one item whatever its level (0.30.0; the user, 2026-12-06: "the CP level of
---gear should be part of the same listing. If we've seen gear of differing CP levels, they should
---all be part of the same stack"). From 0.27.0 each level was an item of its own. The row shows
---the kind its cheapest listing is of, its level after its name where that is under the highest
---(through 0.31.0, by his "If the lowest one is a non-CP 160 item ... you should show that as the
---representative one"; superseded by his words of 2026-12-06, "the one that represents the stack
---should actually be the most profitable": from 0.32.0 the row shows the kind of the listing
---that leaves the most, RepOf, and the index's own `text` stays its cheapest listing's kind).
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
-- and an item's `est` is that of the level its cheapest listing is of (the one its row showed
-- through 0.31.0; from 0.32.0 a row shows the level of the listing that leaves the most, with
-- that level's figure: `rivalGoes` where it is another level)
-- (found in review, 2026-12-06: with one figure a name, a Level 20 piece listed at 500 read as
-- going for the CP 160 pieces' 20,000, a deal with a profit of 17,900).
local RANK_SPAN = 2048      -- over every rank (FinderUtils.Rank: a level to 50, or 1000 and the champion points)
Finder.RANK_SPAN = RANK_SPAN

---What an item of the index goes for at the level of one kind of it, how that price was made and
---its confidence figure. Gear of several kinds has every level priced by the one rule, each by its
---own current listings against its own average (2026-12-06; the plan's S4): `rankEst` holds each
---level's price once the index is built, `rankBasis` how it was made and its figure
---(FinderUtils.PackBasis, with no count of traders in it). Any other item: `est`, and the number
---packed with its traders. (Through part A of 2026-12-06 only the level of the item's cheapest
---listing had the rule; another level kept its average alone.)
---@param held table the index
---@param item integer
---@param itemText string the kind (or its key alone)
---@return number|nil goes nil where that level has no price
---@return string|nil how "average", "listed" or "few"; nil with no price
---@return integer|nil figure the confidence figure; nil with no price
local function PriceAt(held, item, itemText)
    local goes, packed
    local rank = held.kinds[item] and RankOf(itemText)
    if rank and rank ~= RankOf(held.text[item]) then
        local slot = item * RANK_SPAN + rank
        goes, packed = held.rankEst and held.rankEst[slot] or nil, held.rankBasis and held.rankBasis[slot]
    else
        -- (Of gear, the level of its cheapest listing: the item's own figures.)
        goes, packed = held.est[item] or nil, held.traders[item]
    end
    if not goes then
        return nil, nil, nil
    end
    local _traders, figure, how = FinderUtils.Basis(packed)
    return goes, how, figure
end

---An item's counts and its lowest price cannot be put right in a reading kept without reading:
---a Market reading that holds the item goes, any other stays.
---@param key string|nil the item's key; nil: every Market reading (a row of gear goes by the key of the kind that represents it, not by each kind's)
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

---The scans changed: what was read from them is let go. A listing bought: it leaves the rows kept. (Release (b): no
---index is held on any path; the maintained Market store marks what each event touches and its rounds re-work it:
---MarketStoreActions' OnScans, the design's 3. Through 0.54.1 the index was put right here, or let go.)
---@param event string Scan.Listen's
---@param data table|nil
local function OnScans(event, data)
    if event == "page" or event == "begun" then
        return      -- a scan under way began or took a page in: nothing kept has changed
    end
    readKept = nil      -- (one item's read is of the scans as they were: 2026-12-06, part C)
    if event == "added" then
        -- A search found a listing a scan lacked (the player's own included: the readings of listings kept have it as a
        -- row): every Market reading kept is of the scans as they were.
        ForgetReadingsOf(nil)
        return
    end
    if event == "scanned" then
        if data then
            TellScanDeals(data)     -- (the trader's deal marks told from the scan at its end: the design's 4.5)
        end
        return
    end
    if (event ~= "bought" and event ~= "went") or not data then
        if #kept > 0 then
            GSL.Log("finder: %d reading(s) kept let go: %s", #kept, event == "replaced" and "a scan ended" or "the scans changed")
        end
        kept = {}
        return
    end
    -- A listing bought or found gone: the Market readings kept of its item go, and the listing leaves the other rows kept.
    ForgetReadingsOf(data.key or "")
    for position = #kept, 1, -1 do
        local entry = kept[position]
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
-- (A change of the scans lets a Market that stopped trying try again: Finder.BuildThrew.)
Scan.Listen(function(event)
    if event ~= "page" and event ~= "begun" then
        Finder.failed = nil
    end
end)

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
---@return boolean definite the answer may be saved: of gear, only where the piece question was answered for certain (ItemActions saved it)
local function OfGear(category, itemLink)
    if category ~= "gear" then
        return category, true
    end
    -- The ledger's own answer, kept an item id (ItemActions: a piece of the game's set collections).
    local ok, piece = pcall(GSL.Item.IsPiece, itemLink)
    local _key, itemId = StoreUtils.KeyOfLink(itemLink)
    return ok and piece and "setgear" or "gear", ok and itemId ~= nil and Answers.Piece(itemId) ~= nil
end

---@param itemLink string
---@return string a member of FinderUtils.CATEGORIES, never "all"
---@return boolean definite the game said so for certain, of an item it knows: the answer may be saved for good (AnswersActions)
local function AskCategory(itemLink)
    Constants()
    -- A companion's gear is a market of its own: the game files it under armour, weapons and jewelry.
    if GSL.Item.IsCompanions(itemLink) then
        return "companion", true
    end
    -- Anything said below is certain only where the game said the item is no companion's (ItemActions
    -- saved that "no": it does not where the question is missing, fails, or is of an item the game does
    -- not know) and the craft bag's question, where there is one, was answered. (The review of the
    -- lean-memory work, R1: with the companion's question failing, a companion's guards were saved as
    -- "gear" for good.)
    local _key, itemId = StoreUtils.KeyOfLink(itemLink)
    local sure = itemId ~= nil and Answers.Companion(itemId) == false
    -- What goes into the craft bag is a market of its own: it stacks without end and takes no
    -- place in the inventory, whatever tab the game files it under.
    local virtual = rawget(_G, "CanItemLinkBeVirtual")
    if type(virtual) == "function" then
        local ok, can = pcall(virtual, itemLink)
        if ok and can == true then
            return "material", true
        end
        sure = sure and ok
    end
    local getType, getFilters = rawget(_G, "GetItemLinkItemType"), rawget(_G, "GetItemLinkFilterTypeInfo")
    -- The game knows the item where it names its type: only then is "none of these" an answer
    -- (it says no type, and no tab, of an item it does not know).
    local knows = false
    if type(getType) == "function" then
        -- (ItemActions' one question of the item's type: asked once for a companion's, this and its own quality.)
        local itemType = GSL.Item.TypeOf(itemLink)
        knows = itemType ~= nil
        if itemType and byItemType[itemType] then
            local category, definite = OfGear(byItemType[itemType], itemLink)
            return category, definite and sure
        end
    end
    if type(getFilters) == "function" then
        local filters = { pcall(getFilters, itemLink) }
        if filters[1] then
            -- The inventory's own tabs; an item can be under several, the first known one counts.
            for index = 2, #filters do
                if byFilterType[filters[index]] then
                    local category, definite = OfGear(byFilterType[filters[index]], itemLink)
                    return category, definite and knows and sure
                end
            end
            return "other", knows and sure
        end
    end
    return "other", false
end

---What kind of thing an item is, asked of the game once per item id: a furnishing, a recipe or
---plan, a motif, gear, a material, a consumable, or something else. An answer the game gave for
---certain is saved (AnswersActions; the lean-memory plan, P1: through 0.33.0 it was kept for the UI
---load, and the first Market of the next asked again); one it did not is kept for the UI load alone.
---@param itemLink string
---@return string a member of FinderUtils.CATEGORIES, never "all"
function Finder.CategoryOf(itemLink)
    local _key, itemId = StoreUtils.KeyOfLink(itemLink)
    if not itemId then
        return "other"
    end
    local category = categoryOf[itemId] or Answers.Category(itemId)
    if not category then
        local definite
        category, definite = AskCategory(itemLink)
        GSL.Count("categoriesAsked")
        if definite then
            Answers.SetCategory(itemId, category)
            if Answers.Category(itemId) == category then
                return category     -- held once, in the saved variables
            end
        end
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

-- TSC Price Fetcher's two averages for an item in a quality (the quality's, and the item's over
-- every quality) are read through Tsc.Averages: off TSC's own table while it is on and read, else
-- off the Ledger's copy (TscActions; the lean-memory plan, P3). Through 0.33.0 TSC's table was read
-- here (TscEntry), and with TSC switched off there was no figure. The price rule's three readings of
-- an entry (FinderUtils.TscExact, TscEstimate: the higher of the two, TscLowest: the lower) are made
-- of those two numbers.

---The lowest of TSC's averages for an item in a quality (FinderUtils.TscLowest), with no place in hand.
---@param itemId integer
---@param quality integer
---@return number|nil
local function TscLowestOf(itemId, quality)
    -- (gsl-tscline: the quality's own triple, and a figure the TSC line marks "(mismatch)" takes no part, TscUtils.Pick.
    -- Through 0.56.3 a white Mara's Balm Ring's kind took the next quality up's, green's 4,848.)
    local exact, whole, byQuality = Tsc.Averages(itemId, quality, nil)
    if select(2, GSL.TscUtils.Pick(exact, whole, byQuality, false)) then
        whole = nil     -- (the TSC line's "(mismatch)": prices nothing)
    end
    if exact and whole then
        return math.min(exact, whole)
    end
    return exact or whole
end

---@param sale table|nil a listing as the index keeps a would-be deal: { position, stack, price, time, seller, trader, ... }
---@return integer|nil place its item's place in the one item list, where its scan is in the packed form (the copy is read where it lies)
local function SalePlace(sale)
    local record = sale and sale[6] and Scan.Record(sale[6]) or nil
    return record and ScanUtils.IsPacked(record) and sale[1] or nil
end

---Whether TSC Price Fetcher's table is still being read: until then it answers every id with its
---loading sentinel, a table (TSCPriceFetcher2's PlayStation data file: `if not H then return d end`;
---`TSCPriceDataAPI.LOADING`), where it later answers a string or nil.
---@return boolean
local function TscLoading()
    local api = rawget(_G, "TSCPriceDataAPI")
    local data = type(api) == "table" and api.priceData
    if type(data) ~= "table" then
        return false
    end
    local ok, entry = pcall(Index, data, 0)
    return ok and type(entry) == "table"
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
local piecesKept = nil      -- PieceNames' two tables and the item list they were read off: { names, signatures, count, first, last }
local function PieceNames()
    -- Kept while the ledger's item list stands as it was read (gsl-memfirst, the review of 2026-12-07's
    -- morning, its finding 3): made anew it was about 190 KB of garbage a call at the owner's 14,738 items,
    -- and an item's read of gear of several kinds the index does not hold made it at every tooltip. The
    -- list only grows at its end (Store.AddItem) or is renumbered whole (the upkeep), so its length and
    -- its first and last entries say whether it is the list the tables were read off.
    local items = Store.Items()
    local count = #items
    local kept = piecesKept
    if kept and kept.count == count and kept.first == items[1] and kept.last == items[count] then
        return kept.names, kept.signatures
    end
    local names, signatures = {}, {}
    for position, text in ipairs(items) do
        if string.find(text, PIECE_SUFFIX, 1, true) then
            local name = string.match(text, NAME_PATTERN)
            if name then
                names[name] = position
                signatures[Signature(name, 1)] = true
            end
        end
    end
    piecesKept = { names = names, signatures = signatures, count = count, first = items[1], last = items[count] }
    return names, signatures
end

---PieceNames' two tables for the names one item's read asks about, and no other (tip, 2026-12-07): its
---text's own name (PieceOfName) and its gear name (GearVerdict). The walk of the item list compares each
---set piece's name where it lies and makes no string: PieceNames made one a set piece and a table of
---them all, 192 KB of garbage an item's read at the owner's 14,738 items, and an item's tooltip made that
---read for every item the Market's index does not hold (the owner, 2026-12-07 about 01:15: "when hovering
---down items in my craft bag memory kept increasing I think"). For those names the two tables answer as
---PieceNames' do: the last place of a piece of the name, and its signature.
---@param itemText string
---@param gearName string|nil GearKeyOf's name
---@return table<string, integer> names
---@return table<integer, boolean> signatures
local function PieceNamesOf(itemText, gearName)
    local names, signatures = {}, {}
    local own = string.match(itemText, NAME_PATTERN)
    for position, text in ipairs(Store.Items()) do
        if string.find(text, PIECE_SUFFIX, 1, true) then
            local first = string.find(text, ";", 1, true)
            local second = first and string.find(text, ";", first + 1, true)
            if second then
                local length = #text - second
                if own and #own == length and string.find(text, own, second + 1, true) == second + 1 then
                    names[own] = position
                    signatures[Signature(own, 1)] = true
                end
                if gearName and gearName ~= own and #gearName == length and string.find(text, gearName, second + 1, true) == second + 1 then
                    names[gearName] = position
                    signatures[Signature(gearName, 1)] = true
                end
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

---Whether only an item's own place in the ledger counts for its guild figures (its average, sales, spread and
---pace below), never every form of its id. The judging (Query.Positions) counts every form of an id only where the
---id alone says what the item is (Item.IdSaysItem: not an item that goes for its own quality and level); these
---figures, asked nothing of the game, follow it with what is known without asking: a set piece (judged by its piece),
---an id known to go for its own quality (ownQuality, the answers kept), and a key that tells its item apart from the
---id's other keys (FinderUtils.KeyTellsKind: a potion's effects, a Master Writ's requirements and reward).
---(gsl-writconf, 2026-12-07. Through 0.46.0 every form of the id counted but for a set piece: the owner's Master
---Provisioning Writ, never sold, read every Master Provisioning Writ's 52 sales of the week as its own, a rate of
---about 11 a day, confidence 80 and its 10,000 listing a deal of 84%. James: "Yeah, the bug for counting sales on an
---item that never sold, based only on listings, should probably be low confidence.")
---@param text string the item's text
---@param itemId integer
---@param piece boolean its place is the ledger's set piece of its name
---@return boolean
local function OwnOnly(text, itemId, piece)
    return piece or ownQuality[itemId] == true or FinderUtils.KeyTellsKind(text)
end

---The guilds' average a listing may be judged against, without asking the game which. The judging
---goes by the place the item's key names, or by every place of its id where the id alone says
---what the item is (Query.Positions), which only the game can tell: so the higher of the two.
---@param totals GuildSalesLedgerTotals
---@param exact integer|nil the place the item's key names, or the ledger's piece of its name
---@param itemId integer
---@param ownOnly boolean its own place alone counts (OwnOnly): never every form of its id
---@return number|nil average
---@return boolean certain the judging has that average or a lower one, whichever way it goes
local function GuildEstimate(totals, exact, itemId, ownOnly)
    local byKey = nil
    if exact and (totals.count[exact] or 0) >= DealsUtils.MIN_GUILD_SALES then
        byKey = QueryUtils.Average(totals, exact)
    end
    local held = not ownOnly and Store.HeldUnderId(itemId) or nil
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
---@param ownOnly boolean OwnOnly's
---@return integer sales
local function GuildSales(totals, exact, itemId, ownOnly)
    local byKey = exact and (totals.count[exact] or 0) or 0
    local held = not ownOnly and Store.HeldUnderId(itemId) or nil
    if held == nil or held == exact then
        return byKey
    end
    local byId = 0
    for _, position in ipairs(type(held) == "table" and held or { held }) do
        byId = byId + (totals.count[position] or 0)
    end
    return math.max(byKey, byId)
end

---The guilds' sales of an item in the Days counted by their cheapest, dearest and mean, over the
---places GuildSales counts them under (the larger count's): what the median of its known sales is
---worked out of (FinderUtils.SalesMedian; 2026-12-06, sales-first).
---@return integer count
---@return number|nil lo
---@return number|nil hi
---@return number|nil mean
local function GuildSpread(totals, exact, itemId, ownOnly)
    local positions = exact and { exact } or {}
    local held = not ownOnly and Store.HeldUnderId(itemId) or nil
    if held ~= nil and held ~= exact then
        local byId = {}
        for _, position in ipairs(type(held) == "table" and held or { held }) do
            byId[#byId + 1] = position
        end
        if GuildSales(totals, nil, itemId, ownOnly) > (exact and (totals.count[exact] or 0) or 0) then
            positions = byId
        end
    end
    local count, units, gold, lo, hi = 0, 0, 0, nil, nil
    for _, position in ipairs(positions) do
        local c = totals.count[position] or 0
        if c > 0 then
            count, units, gold = count + c, units + (totals.units[position] or 0), gold + (totals.gold[position] or 0)
            -- (A position whose sales in the Days counted are all in folded lines has a count and no
            -- cheapest or dearest: those are of single sales alone (QueryUtils' totals). Compared as
            -- they stood, an item held under two positions, one of them folded, threw here and the
            -- Market's building with it: the owner's console, 0.36.0 to 0.37.0.)
            local l, h = totals.lo[position], totals.hi[position]
            if l and (not lo or l < lo) then
                lo = l
            end
            if h and (not hi or h > hi) then
                hi = h
            end
        end
    end
    return count, lo, hi, units > 0 and gold / units or nil
end

---When the guilds' newest and second-newest sales of an item were, over the places GuildSales counts.
---@param totals GuildSalesLedgerTotals
---@param exact integer|nil
---@param itemId integer
---@param ownOnly boolean OwnOnly's
---@return integer|nil second
---@return integer|nil newest
local function GuildPace(totals, exact, itemId, ownOnly)
    local positions = {}
    if exact then
        positions[1] = exact
    end
    local held = not ownOnly and Store.HeldUnderId(itemId) or nil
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
---(With wantGoes a seventh: the guilds' average alone where it counts, for gear of one name; an
---eighth, what listings of it probably sold for; and a ninth, whether TSC has an average of it that
---counts in what it goes for: the confidence figure's, 2026-12-06.)
---@return fun(item: integer): number|false, boolean, integer, integer|nil, integer|nil, number|false an item's estimate, whether it is a fast seller, the guilds' sales of it in the Days counted, when their second-newest and newest sales of it were, and (wantGoes) what it goes for
---(2026-12-06, sales-first: with `gonePrices`, by item key the prices for one of the listings gone
---that count as sales, a twelfth: what its price is anchored on, the median of its known sales
---where MIN_SOLD or more are known (FinderUtils.SalesAnchor; not of what may be gear, whose kinds are
---one item), which is then what it goes for, and the upper bound is no lower than it; and a
---thirteenth, whether TSC's figure is set aside (FinderUtils.TscPart). At the merge of 0.35.0 the
---eleventh stays the lean-memory build's, the lower of TSC's two averages, and the two move after it.)
---Whether a piece the Estimator meets is a companion's, asked of the game for the index building alone (the release
---gate's review of gsl-tsc, S1): a first question about an item costs add-on memory no collection gives back, so, as
---the gear names' (GearVerdict), none with the pool within GEAR_ASK_ROOM_MB of a building's stop, and each counted
---(companionAsked, companionNotAsked; and on the job's `found`, which its closing line names). The answer is saved an
---item id (Item.IsCompanions), so an item is asked about once.
---@param text string the item's text
---@param found table the job's counts (Estimator's): `asked`, `notAsked` added to
---@return boolean|nil companion nil where the game was not asked
local function AskCompanion(text, found)
    local used = GSL.PoolMb()
    if used and used >= POOL_STOP_MB - GEAR_ASK_ROOM_MB then
        GSL.Count("companionNotAsked")
        found.notAsked = (found.notAsked or 0) + 1
        return nil
    end
    GSL.Count("companionAsked")
    found.asked = (found.asked or 0) + 1
    return GSL.Item.IsCompanions(StoreUtils.LinkOfKey(string.match(text, "^[^;]*")) or "") == true
end

---(`ask`, an eighth: the index building's and the deals' readings', the game may be asked whether a piece is a
---companion's, AskCompanion.)
local function Estimator(record, pieceNames, pieceSignatures, found, fastSales, wantGoes, gonePrices, ask)
    SeedOwn()
    local totals = Query.Stats()
    -- (In the packed form a listing's item is a place of the one item list: the copy of TSC's averages is read where it lies.)
    local packed = ScanUtils.IsPacked(record)
    ---@param position integer
    ---@return number|false estimate, boolean fast, integer sales, integer|nil second, integer|nil newest, number|false goes
    local function Work(position)
        local estimate, fast, sales, second, newest, goes, guildGoes, went, tscGoes, anchor, tscAside = false, false, 0, nil, nil, false, nil, nil, nil, nil, nil
        -- Read off the item text's bytes: a store has thousands of items, and a string each would be megabytes.
        local text = Scan.ItemsOf(record)[position]
        local itemId, level, quality = StoreUtils.ItemNumbers(text)
        if not itemId then
            return estimate, fast, sales, second, newest, goes, guildGoes
        end
        -- TSC's average of the quality, and of the item over every quality (Tsc.Averages). The estimate
        -- takes the quality's alone for gear known to go for its own quality, else the higher of the two.
        -- A companion's piece is read at its own quality's triple (TscUtils.QualityIndex), and its Item Avg, one figure
        -- over every piece of its name in every trait and quality, is no price of it (gsl-tsc; James, 2026-12-08 about
        -- 14:20: "A green companion ring with that trait definitely does not sell for 124k."). The game's answer is
        -- saved an item id; where none is, the index building (`ask`) asks the game about this one item alone when the
        -- Item Avg would otherwise stand for it: under level 2 (as companion gear is), not known to go for its own
        -- quality, and TSC keeping figures by quality for the id (an entry with the Item Avg alone, a material's or a
        -- motif's, asks nothing); gated and counted (AskCompanion; the deals' readings ask too). A scan's page bound and one item's read (the row
        -- or tooltip under the cursor) ask nothing and read the saved answer: unknown reads as no, as through 0.54.0.
        local companion = Answers.Companion(itemId)
        local exact, whole, byQuality = Tsc.Averages(itemId, quality, packed and position or nil)
        if ask and companion == nil and whole and byQuality and level < MIN_GEAR_LEVEL and not ownQuality[itemId] then
            companion = AskCompanion(text, found)
        end
        local own = ownQuality[itemId] or companion == true
        -- A figure the TSC line marks "(mismatch)" (TscUtils.Pick: TSC keeps figures by quality for the id, none of this
        -- quality) prices, bounds and judges nothing. (gsl-tscline; James, 2026-12-08 about 16:50: "if we know that TSC
        -- matches the gear the same way that we do, then we show the price".)
        if select(2, GSL.TscUtils.Pick(exact, whole, byQuality, companion == true)) then     -- (as the line marks it, Tooltip.TscShown)
            whole = nil
        end
        local tsc = exact
        if not own and whole and (not exact or whole > exact) then
            tsc = whole
        end
        local guild, certain, piece = nil, true, false
        if totals then
            local item = Store.FindItemLike(text, itemId)
            if not item and level >= MIN_GEAR_LEVEL then
                -- A scan keeps a set piece under its trait's own key: the ledger's piece of that name stands in.
                item = PieceOfName(text, pieceNames, pieceSignatures)
                piece = item ~= nil
            end
            local ownOnly = OwnOnly(text, itemId, piece)
            guild, certain = GuildEstimate(totals, item, itemId, ownOnly)
            sales = GuildSales(totals, item, itemId, ownOnly)
            fast = fastSales > 0 and sales >= fastSales
            second, newest = GuildPace(totals, item, itemId, ownOnly)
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
        -- What listings of it at other traders probably sold for (0.31.0). Where it is the only
        -- figure there is, it is the bound: the judging takes it alone then, and an item with
        -- no average was passed over as no would-be deal (found in review, 2026-12-06: 766 of
        -- 14,400 listings, every one an item with this figure and no other). Beside another
        -- figure it only lowers what the judging takes, so the bound stands.
        went = GSL.Gone and GSL.Gone.Figure(string.match(text, "^[^;]*")) or nil
        if not estimate then
            estimate = went or false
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
            if piece then
                tscGoes = whole or exact
            elseif exact then
                tscGoes = exact
            elseif level < MIN_GEAR_LEVEL and not own then
                tscGoes = whole
            end
            -- The guilds' part counts from MIN_GUILD_SALES sales, as in the judging.
            guildGoes = (guild and certain and sales >= DealsUtils.MIN_GUILD_SALES) and guild or nil
            -- And what listings of it at other traders probably sold for (above): the lowest of the three.
            goes = DealsUtils.Lowest(tscGoes, guildGoes, went) or false
            -- Sales first (2026-12-06; FinderUtils, "sales first"): with MIN_SOLD or more known sales
            -- the median of them, which TSC's average takes no part in.
            if totals and gonePrices and FinderUtils.GearName(text) == nil then
                -- (The guilds' part where it counts as their average does: `certain`, GuildEstimate.)
                local count, lo, hi, mean = 0, nil, nil, nil
                if certain then
                    count, lo, hi, mean = GuildSpread(totals, Store.FindItemLike(text, itemId), itemId, OwnOnly(text, itemId, false))
                end
                anchor = FinderUtils.SalesAnchor(count, lo, hi, mean, gonePrices[string.match(text, "^[^;]*")])
                if anchor then
                    goes, estimate = anchor, math.max(estimate or 0, anchor)
                end
            end
            -- When TSC's figure counts (sales-first part 2; FinderUtils, "when TSC's figure counts"): set
            -- aside, it takes no part in what it goes for, the upper bound or the confidence figure.
            tscAside = FinderUtils.TscPart(text, tscGoes, anchor)
            if tscAside then
                goes = anchor or DealsUtils.Lowest(nil, guildGoes, went) or false
                estimate = (certain and guild) or went or false
                if anchor then
                    estimate = math.max(estimate or 0, anchor)
                end
            end
        end
        -- (And whether TSC's part of it is there: the confidence figure counts it. 2026-12-06.)
        -- (And TSC's part itself, a tenth: an item's account in the log reads it, gsl-explain part B.)
        -- (And an eleventh, the lower of TSC's two averages: what a kind of gear adds to what the gear goes for;
        -- none where TSC's figure is set aside, which counts for nothing: the merge of 0.35.0 into sales-first.)
        -- (A twelfth and thirteenth: the anchor and whether TSC's figure is set aside. Sales-first.)
        local low = nil
        if tscAside then
            low = nil
        elseif companion == true then
            low = exact     -- (a companion's piece: its own quality's figure alone, gsl-tsc)
        else
            low = (exact and whole) and math.min(exact, whole) or exact or whole
        end
        return estimate, fast, sales, second, newest, goes, guildGoes, went, tscGoes ~= nil and not tscAside, tscGoes, low, anchor, tscAside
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

---What a scan's pages are picked over by before any listing of theirs is judged in full: the
---index's own bound (Estimator), worked out of TSC's table and the guilds' totals with no question
---to the game. A listing that cannot be a deal against it is passed over.
---
---Judging a listing in full asks the game about its item (is it a set piece, its quality, its
---name), and a first question about an item costs add-on memory no collection gives back: about
---0.8 KB. Through 0.30.0 a scan judged every listing of every page, some 3,400 items a store,
---and the add-on pool rose 3 to 6 MB a store scanned until the game's limit stopped the scans
---(the user's logs, 2026-12-06: 72 MB with the Market up, 85 MB two stores later; "maybe we
---arent garbage collecting correctly": the collections ran, and freed nothing of it). With the
---bound about one in fifty of a store's listings are judged (114 of 6,000 in the harness), the
---ones the Market would call would-be deals.
---@param record GuildSalesLedgerTrader the scan under way
---@return (fun(position: integer, stack: integer, price: integer): boolean)|nil mayDeal nil while the guilds' totals are not read (every listing is judged then, as before)
function Finder.PageBound(record)
    if not Query.Stats() then
        return nil
    end
    local rule = Deals.Rule()
    local names, signatures = PieceNames()
    local estimateOf = Estimator(record, names, signatures, { tsc = 0, guild = 0 }, rule.fastSales)
    local floorKeep = math.min(rule.threshold, rule.quick)
    return function(position, stack, price)
        local estimate, _fast, sales = estimateOf(position)
        -- (2026-12-06, part C: an upper bound still, now that a trader's results judge by the
        -- index's price, which may lie above the averages: the larger of the two where the index
        -- stands and has a price of the item that is no "few" one, which judges nothing.)
        -- (release (b): the store's view, as every reader reads it)
        local held = Finder.Readable()      -- (defined below this function: read through Finder at the call)
        local text = held and not held.updating and Scan.ItemsOf(record)[position] or nil
        local item = text and held.byText[text] or nil
        if item and held.count[item] > 0 then
            local goes, how = PriceAt(held, item, text)
            if goes and how ~= FinderUtils.FEW and (not estimate or goes > estimate) then
                estimate = goes
            end
        end
        if not estimate then
            return false
        end
        local margin = DealsUtils.Margin(price, stack, estimate, KEEP_SHARE)
        return margin >= floorKeep and margin >= DealsUtils.Floor(sales, rule)
    end
end

---A listing as a row of the screen.
---@param sale table { item, stack, price, expiry, seller, traderId } as a top list keeps it
---@return table|nil row nil where the scan is gone
local function RowOf(sale)
    local record = Scan.Record(sale[6])
    local key, quality, name = StoreUtils.ReadItem(record and Scan.ItemsOf(record)[sale[1]])
    if not key then
        return nil
    end
    -- (Gear under the highest level says its level: listings of every level are one item's.)
    local text = Scan.ItemsOf(record)[sale[1]]
    local level = FinderUtils.GearName(text) and FinderUtils.RankLabel(RankOf(text)) or ""
    if level ~= "" then
        name = GSL.Fmt("%s (%s)", name, level)
    end
    return { trader = sale[6], item = sale[1], key = key, quality = quality, name = name, stack = sale[2], price = sale[3], expiry = sale[4], seller = sale[5] }
end

---TSC's average for a listing of a scan as the ledger counts items: Tooltip.TscPrice's rule (a
---set piece goes for TSC's Item Avg; other gear for its own quality's average or none; everything
---else for the quality's, else the item's), worked out of the item's id and the quality its text
---has, with no question put through TSC's own API (the lean-memory plan, P2 and P3). Through
---0.33.0 the judging asked TSC by link, and TSC asked the game the link's id and quality: a first
---question about the item at every UI load, and no answer at all with TSC switched off. The two
---averages are TSC's own table's while it is on, else the Ledger's copy's (TscActions); whether
---the item is a piece and whether it goes for its own quality are the saved answers (ItemActions).
---@param row table a listing of a scan: { key, quality, trader, item (its place in the scan's item list) }
---@param link string the link of its key
---@return number|nil
local function TscJudged(row, link)
    local itemId = StoreUtils.ItemNumbers(row.key)
    if not itemId then
        return nil
    end
    -- (The place is the one item list's where the listing's scan is in the packed form: the copy is read where it lies.)
    local record = row.trader and row.item and Scan.Record(row.trader) or nil
    local exact, whole, byQuality = Tsc.Averages(itemId, row.quality or 0, record and ScanUtils.IsPacked(record) and row.item or nil)
    if not (exact or whole) then
        return nil
    end
    if select(2, GSL.TscUtils.Pick(exact, whole, byQuality, false)) then
        return nil      -- the TSC line's "(mismatch)": no figure of this item judges it (gsl-tscline)
    end
    local piece = GSL.Item.IsPiece(link)
    if piece and whole then
        return whole
    end
    if not exact and not piece and GSL.Item.OwnQuality(link) then
        return nil      -- the item-wide average is no price for gear that goes for its own quality
    end
    return exact or whole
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
    local tsc = TscJudged(row, link)
    -- And what listings of it at other traders probably sold for (0.31.0, GoneActions).
    local went = GSL.Gone and GSL.Gone.Figure(row.key) or nil
    local margin, marginTsc, marginGuild, marginWent = DealsUtils.Judge(row.price, row.stack, tsc, guild, guildSales, KEEP_SHARE, went)
    return margin, marginTsc, marginGuild, tsc, guild, guildSales, second, went, marginWent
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
    -- How fast an item sells as the Market has it: listings a rescan found gone count as sales beside
    -- the guilds' (review R1 of 0.33.0, blocker 1; the owner, 2026-12-06 19:40, on 0.32.0: "The item
    -- did not have the gold outline or the profit-in-percent information on it."). The index's pace
    -- where it is in hand; with none, the listings found gone read once for this reading. Until then
    -- the guilds' sales alone, so an item the Market showed in gold under Deals was left out here.
    -- (From the storage rework on a pace is counts, QueryUtils.PaceAddSale: with no index in hand the
    -- guilds' counts and the gone listings' are added, as the index adds them; with one, the faster
    -- of its pace and the guilds' own by rank. Through 0.33.0 the second-newest of their times.)
    local gonePaces = nil
    ---@param text string the item's text in its scan
    ---@param second number|nil the guilds' pace of it (the Estimator's)
    ---@return number|nil pace DealsUtils.Tier's
    local function SellsBy(text, second)
        local pace, inHand = Finder.PaceOf(text)
        if not inHand then
            gonePaces = gonePaces or Finder.GonePaceOf(nil)
            return QueryUtils.PaceSum(second, gonePaces[StoreUtils.KeyOfItem(text)])
        end
        return DealsUtils.FasterPace(pace, second)
    end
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
                            FinderUtils.SetAgainstOthers(row, listedByText[record and Scan.ItemsOf(record)[row.item] or ""], KEEP_SHARE)
                            if row.margin >= DealsUtils.Floor(row.sales, rule) then
                                left[#left + 1] = row
                            end
                        end
                        crowded = #rows - #left
                        rows = left
                        return true
                    end
                    if traderId ~= current then
                        -- (one memo for the job, emptied in place at each trader: its room is reused, not remade)
                        if listedAt then
                            for position in pairs(listedAt) do
                                listedAt[position] = nil
                            end
                        else
                            listedAt = {}
                        end
                        current = traderId
                        listedSkip = Scan.SellerPlace(Scan.Record(traderId), me)
                    end
                    FinderUtils.AddListed(listedByText, listedAt, block, Scan.ItemsOf(Scan.Record(traderId)), now, listedSkip, countCursor.t0)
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
                        local estimateOf = Estimator(record, pieceNames, pieceSignatures, found, rule.fastSales, nil, nil, true)
                        local items = Scan.ItemsOf(record)
                        if rule.minTier > 0 then
                            -- An item not known to sell as fast as asked for takes no place among the
                            -- would-be deals (they are the best few hundred of a hundred thousand listings).
                            local inner = estimateOf
                            estimateOf = function(position)
                                local estimate, fast, sales, second = inner(position)
                                if estimate and DealsUtils.Tier(SellsBy(items[position] or "", second)) < rule.minTier then
                                    return false, fast, sales, second
                                end
                                return estimate, fast, sales, second
                            end
                        end
                        state = { estimateOf = estimateOf, skip = Scan.SellerPlace(record, me) }
                    end
                    listings = listings + FinderUtils.AddCandidates(top, block, traderId, now, state.skip, state.estimateOf, KEEP_SHARE, rule.threshold, quickTop, rule.quick, cursor.t0)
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
                    local margin, marginTsc, marginGuild, tsc, guild, guildSales, second, went, marginWent = Judge(row)
                    local record = Scan.Record(row.trader)
                    local tier = DealsUtils.Tier(SellsBy(record and Scan.ItemsOf(record)[row.item] or "", second))
                    -- A deal by its price, on an item not known to sell as fast as asked for, is none.
                    if margin and margin >= DealsUtils.Floor(guildSales, rule) and DealsUtils.Sells(tier, rule) then
                        row.margin, row.marginTsc, row.marginGuild, row.marginWent = margin, marginTsc, marginGuild, marginWent
                        -- The average for one the margin was worked out from: the lowest of those there are.
                        row.fromGuild = marginGuild ~= nil and margin == marginGuild
                        row.fromWent = (not row.fromGuild and marginWent ~= nil and margin == marginWent) or nil
                        row.average = row.fromGuild and guild or row.fromWent and went or tsc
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
                local text = record and Scan.ItemsOf(record)[row.item]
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
            GSL.Log("finder: %d deal(s) of %d gold or more%s%s in %d listing(s) of %d scan(s)%s; %d would-be deal(s) judged%s%s; %d no deal against %d or more cheaper listings of the item; averages for %d item(s) from TSC's table, %d from the guilds; %d item(s) known to go for their own quality; the game asked about %d piece(s) whether a companion's (%d not, for want of room); %d ms; %s",
                #rows, rule.threshold, rule.fastSales > 0 and GSL.Fmt(" (%d of them on fast sellers, sold %d times or more, from %d gold)", fast, rule.fastSales, rule.quick) or "",
                rule.minTier > 0 and GSL.Fmt(", on items with %s", DealsUtils.TIER_WORDS[rule.minTier]) or "",
                listings, #ids, spec.traderId and " (one trader's)" or "", #candidates, over > 0 and GSL.Fmt(", %d more left out", over) or "", round > 1 and GSL.Fmt(", in %d readings", round) or "",
                crowded, FinderUtils.CROWD,
                found.tsc, found.guild, ownQualityKept, found.asked or 0, found.notAsked or 0, GetGameTimeMilliseconds() - startedMs, GSL.MemText())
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
--   traders   how many traders list it, packed from 2026-12-06 with the item's confidence figure, how its
--             price was made and whether TSC has an average (FinderUtils.PackBasis): read it through
--             FinderUtils.Basis, MadeBy
--   deal      [item] = the listing of it that is a deal (a row as Finder.Deals makes them); few
--   gone      [item] = listings of it kept as gone between scans (GoneActions); few
--
-- Gear of one name is one item, whatever its trait, quality, level, style and enchantment
-- (FinderUtils.GearName, GearVerdict): `byText` has every kind's text for it, and
--   byName    [name and level] = the item, for every text that may be gear's (the first of a name and level: FinderUtils.GearKey)
--   kinds     [item] = how many kinds of it the listings read hold; only gear of two or more
--   tscLow    [item] = the lowest of TSC's averages for its kinds of the level its row shows; the same items
--   rankEst, rankTsc  [item * RANK_SPAN + rank] = a level's price by the rule (the lowest average of its kinds while building, and still for the level of the item's cheapest listing, whose price is `est`), and the lowest of TSC's (PriceAt)
--   rankBasis [item * RANK_SPAN + rank] = how a level's price was made and its confidence figure (FinderUtils.Basis); 2026-12-06
-- Its `text` is its cheapest listing's kind (the row's quality, icon and tooltip), and `est` the
-- lowest average there is for any kind of it of that kind's level, TSC's or the guilds' (the user: "use the cheapest
-- of the TSE averages for the item and put them all together in our own list. When they are
-- aggregated, the icon you should show is for whatever the lowest-price one is").
local MAX_JUDGED = 1500         -- would-be deals judged in full a building: each is questions to the game
local RANK_ITEMS_PER_FRAME = 20000  -- items of the scans' own lists looked up a frame, where the rank pass finds the scans to read (two table reads each)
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
local INDEX_ROOM_MB = 8     -- what building the index has taken at most (6 to 9 MB over 24 scans, the same logs)
local ROWS_ROOM_MB = 2      -- what a table of rows from the index takes

-- The valve (0.31.2). The index is kept through scans and after the table closes because the
-- user asked for that (2026-12-05: "it seems to rebuild probably every time ... just keep a
-- cached version until we make a new scan, until we add new data"); it is about 5 MB of the
-- add-on pool (his logs: 72.18 to 77.13 MB as it was built with nothing else running). The one
-- exception to that, from 0.31.2: a trader left with the pool at 80 MB or more lets it
-- go, since from there the next arrival or screen may meet the 90 the game switches every add-on
-- off at (the user, 2026-12-06: "after a scan ... the memory usage is definitely going way, way
-- up ... Even when I exit the trader, it's not going back down again"). The price is the next
-- opening of the Market, which builds it again (about 10 s) and for that needs INDEX_ROOM_MB
-- under the 90 where an index held needs ROWS_ROOM_MB: at 82 MB or more after a let-go the
-- Market says it has no room until memory falls. Under the mark nothing changes.
-- The safeguard (2026-12-06, the router's decision after the owner's words of 20:00): the valve is
-- kept, made a last resort. The index is kept between traders in ordinary use, and let go at a
-- trader's leaving only where the pool then and what a visit with the index kept has cost at most
-- in this UI load would reach LET_GO_MARK_MB (the user, 2026-12-06 20:00: "it's fine to have
-- safeguards in the code against hitting the limit because we know that we're going to expand
-- ... the focus for development right now is just on minimizing memory"; 19:50: "you're so
-- fucking preoccupied about the 80 MB limit"). This supersedes the router's call of 2026-12-06
-- that let it go at every leaving at 80 MB or more (the constant LET_GO_AT_MB until then): in his six sessions it fired 11
-- times, gave back 0 to 1.1 MB at once, and each next visit built the index again for +6.2 to
-- +10.5 MB and ended higher than it began, where a visit that kept it cost +0.15 to +0.19.
-- A visit's cost is the pool's rise from the trader's opening to its leaving, on a visit with
-- the index kept throughout (none built on it); VISIT_COST_MB stands for it until one is
-- measured. 88 stands clear of the 90 the game switches the add-ons off at, the same for
-- every player and not tuned to one console.
-- The visit under way and what visits cost (module fields, outside the index's closures):
-- opened { atMb, token } from the trader's opening to its leaving; costMb the largest measured.
-- The Market's readings in the queue (Finder.Trade's jobs, until their Done, dropped ones too): each holds the index it began on.
local tradeJobs = {}

---@return boolean a reading of the Market is on the queue, not dropped (the maintained Market store's round ends at its batch boundary for it)
function Finder.ReadingWaits()
    for job in pairs(tradeJobs) do
        if not job.cancelled then
            return true
        end
    end
    return false
end

---The next building of the index collects twice first (a store's round has just ended under a reading that builds).
function Finder.CollectBeforeBuilding()
    collectDue = true
end

---@return boolean the index is being built (a job dropped mid-way leaves the building for the next)
function Finder.IsBuilding()
    return building ~= nil
end

---@return boolean the index is being built or put right: either reads the scans' blocks by position over frames (the daily pass waits, Daily.Quiet)
function Finder.Busy()
    return building ~= nil or pendingUpdate ~= nil
end

---@param needMb number
---@param noCollect boolean|nil true: the pool as it stands, nothing collected (a caller that collects one a frame itself:
---  the maintained Market store's round; two collections in one frame were its 128-134 ms frames, console-0540.md F1)
---@return number|nil used the pool, in MB, where it has no room for that much more; nil where it has (or the client has no pool)
function Finder.NoRoom(needMb, noCollect)
    local used = GSL.PoolMb()
    if not used or used + needMb < POOL_OFF_MB then
        return nil
    end
    if noCollect then
        return used
    end
    -- Twice: the console's collector leaves much standing after one.
    GSL.Query.Collect(2)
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
    GSL.Query.Collect(2)
    local after = GSL.PoolMb() or used
    GSL.Count("collectionsAtTheLimit")
    GSL.Log("finder: the add-on pool reached %.1f MB while the scans were read: %.1f after two collections of %d ms together", used, after, GetGameTimeMilliseconds() - startedMs)
    if after >= POOL_STOP_MB then
        return after
    end
    return nil
end



---Tests only: the index a test built or set (Finder.BuildIndexForTests, Finder.SetIndexForTests). Release (b) holds no
---index on any path of the add-on's own: nothing else sets it, so every reader reads the store (Readable).
---@return table|nil the index
IndexHeld = function()
    return index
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
    -- (`update.only`: the maintained Market store's round hands its batch's places as a test of a scan's block, so its
    -- putting right reads only the blocks that hold one of them: every other listing is of another group, which the
    -- scratch's sentinel passes over anyway. Through 0.54.0 a round of one group read every scan, 1.4 s of the add-on's
    -- own work on his console: console-0540.md F1, console.log L26300-26305.)
    local only = update and update.only or nil
    cursor.only = only
    local me = GetDisplayName()
    local floorKeep = math.min(rule.threshold, rule.quick)
    local built = update and update.held or { n = 0, byText = {}, text = {}, est = {}, sales = {}, count = {}, units = {}, total = {}, lo = {}, soonest = {}, traders = {}, deal = {}, gone = {},
        seen = {}, pace = {}, loAt = {}, byName = {}, kinds = {}, tscLow = {}, token = {}, at = now, signature = IndexSignature(rule), salesAdded = Query.SalesAdded(), scans = #ids }
    local byName, kinds, tscLow = built.byName, built.kinds, built.tscLow
    -- [item] = the key of its listing whose judging waits for a view (P2, above).
    built.wait = built.wait or {}
    -- Built or put right while TSC Price Fetcher's table is still read: its items may lack TSC's
    -- figure, so the index notes it, and once the table is ready the Market's next reading has
    -- every item put right (Finder.Trade). Asked here, once a building, not of the step below.
    if TscLoading() then
        built.tscLoading = true
    end
    -- [item] = the average of an item whose current listings made another figure of it, lower or
    -- higher (Going). How a price was made is kept in the number packed with the item's count of
    -- traders (below); read the two together with FinderUtils.MadeBy(avg[item], traders[item]).
    -- (Through 2026-12-05 only the average of an item its listings lowered; through part A of
    -- 2026-12-06 `avg` said how as well: false for the listings alone with no average, and
    -- FinderUtils.FEW for one to four with none. 3,107 such marks of 14,293 items in the memory
    -- harness held 0.10 MB; they are in the packed number now, which costs nothing more.)
    built.avg = built.avg or {}
    built.loStack = built.loStack or {}     -- [item] = how many its cheapest listing is of (the Market's "500 x 200")
    -- [item] = when its cheapest listing runs out, and rivalEnds the same of its rival below: whence the age now of
    -- the listing that represents the row, the Market's Age (after 0.33.3; the user, 2026-12-06, about 21:25: "I think that we should add a column on the market table for age, which shows the age of that listing.").
    -- Filled where the cheapest and the rival are picked, by the listing's own expiry, which the reading has in hand.
    built.loEnds = built.loEnds or {}
    -- The one other listing of an item that leaves more than its cheapest, where there is one:
    -- the listing that represents the item's row (FinderUtils, "the listing that represents an
    -- item"; 0.32.0). Its price, its stack, its trader; for gear its kind, and what its level
    -- goes for where that is another level than the cheapest listing's. Few items have one, so
    -- these five are small beside the others.
    built.rival, built.rivalStack, built.rivalAt, built.rivalKind, built.rivalGoes = built.rival or {}, built.rivalStack or {}, built.rivalAt or {}, built.rivalKind or {}, built.rivalGoes or {}
    built.rivalEnds = built.rivalEnds or {}
    -- [item] = why no deal is held of the item, where the index names a reason (FinderUtils.WHY_*; gsl-miss).
    built.why = built.why or {}
    -- While building (hung on the index, since the functions below have no upvalue to spare;
    -- taken off at the end): every item's rival as the scans are read, of which those that
    -- leave more are kept above; and the items whose rival a pass of its own finds.
    built.rivals = FinderUtils.NewRivals()
    built.rankEst, built.rankTsc = built.rankEst or {}, built.rankTsc or {}
    -- [item * RANK_SPAN + rank] = how a level's price was made and its confidence figure
    -- (FinderUtils.PackBasis; 2026-12-06), for every level of gear of several kinds with a price.
    -- From the building's end `rankEst` holds the price by the rule of each level but the item's
    -- own (Levels; the own level's is `est`); while it is built, the lowest average of the level's kinds.
    built.rankBasis = built.rankBasis or {}
    -- While building (one table hung on the index for the same reason, taken off at the end):
    -- what is counted of each item's current listings for its price (2026-12-06; FinderUtils,
    -- "the price: current listings first"). `n` how many, `b` how many of them bargains; and
    -- for the few items the cheapest three do not settle, `line` (FinderUtils.NewLines): the cheapest `want` of their
    -- line from `floor` up, kept while the scans are read once more (`at`: when the scan being
    -- read then ended).
    -- `clock` is what "current" is reckoned from: when the index was built. A putting right
    -- reckons from the same moment, so every price of one index is of one clock and an index
    -- put right is the one a building at that moment would give, whichever scan has crossed
    -- the three days since (the index is let go after KEPT_MAX_AGE_S, and the next is of its
    -- own moment). A scan that came since is current by any clock.
    -- `tsc` [item] = true where TSC has an average of it that counts in what it goes for (the
    -- Estimator's reckoning, asked nothing more of the game): for the confidence figure.
    -- (2026-12-06, part G: what an unsold cheap listing says about the price.) `w` [item] what its
    -- current listings weigh together and `wb` what its bargains weigh (FinderUtils.WeightOf: a
    -- listing's age and its trader's traffic), and the weights of those kept in `line` with them,
    -- beside them; `traffic` [trader] each trader's (Finder.TrafficOf, read once a building from
    -- the comparisons its gone record keeps), `tr` the one of the trader being read once more.
    built.cur = { n = {}, b = {}, w = {}, wb = {}, want = {}, floor = {}, tsc = {}, traffic = {}, at = 0, clock = built.at,
        -- [item] = TSC's lowest average for the kind its first listing was of, false with none: what a second
        -- kind of its name adds to the gear's figures (Read). Kept for the building alone, so that it is not
        -- looked up again with no place in hand: with TSC switched off that was a walk over the whole copy a
        -- gear name (the review of the lean-memory work, R2).
        low = {},
        -- [item] = the cheapest of its current listings left unsold for days, of an item its listings alone price:
        -- the most its price may be, and no part of its line (Unsold; gsl-writconf).
        cap = {} }
    -- [key] the cheapest of an item's (or a level's) line kept as the scans are read once more, with their weights:
    -- FinderUtils.KeepLine's list and weights for every key in flat arrays (FinderUtils.NewLines). (gsl-lean,
    -- 2026-12-08: through 0.51.0 two tables a key, 10,758 at the owner's bench, thrown away at the building's end.)
    built.cur.line = FinderUtils.NewLines()
    local folded = {}   -- while building: the kinds of gear (their texts) taken into their item's figures
    local asked = GSL.diagnostics.counters.gearNamesAsked or 0
    local byText, text, est, sales, count, units, total, lo, soonest, traders = built.byText, built.text, built.est, built.sales, built.count, built.units, built.total, built.lo,
        built.soonest, built.traders
    -- Putting right: the items it is for, emptied; `met` says which of them a listing was found of.
    local touched, met, touchedCount = update and update.touched or nil, update and {} or nil, 0
    -- (Emptied in steps, the first of the putting right's own, a look at the deadline every 100 items: a store round's
    -- batch of 1,000 emptied as the builder was made was a step of 20 console ms on the bench: console-0540.md F1.)
    local emptyKey, emptyDone = nil, touched == nil
    local function EmptyTouched(deadlineMs)
        local n = 0
        while true do
            local item = next(touched, emptyKey)
            if item == nil then
                break
            end
            emptyKey = item
            touchedCount = touchedCount + 1
            -- What its listings said it goes for is theirs: its average is back until they are read again.
            -- (Or it has none: a price its listings alone made is theirs as well.) Read before its
            -- count of traders is emptied: how the price was made is packed with it.
            if FinderUtils.MadeBy(built.avg[item], traders[item]) ~= "average" then
                est[item], built.avg[item] = built.avg[item] or false, nil
            end
            count[item], units[item], total[item], traders[item] = 0, 0, 0, 0
            lo[item], soonest[item], built.seen[item], built.deal[item], built.gone[item], built.pace[item] = nil, nil, nil, nil, nil, nil
            built.wait[item] = nil
            built.loAt[item] = nil
            built.loStack[item] = nil
            built.loEnds[item] = nil
            built.why[item] = nil
            FinderUtils.NoRival(built, item)
            -- Gear is read as a building reads it: one kind's until a second is met.
            kinds[item], tscLow[item] = nil, nil
            n = n + 1
            if n >= 100 then
                n = 0
                if GetGameTimeMilliseconds() >= deadlineMs then
                    return false
                end
            end
        end
        -- And its levels' figures (a few thousand slots in all, walked once a putting right).
        for _, slots in ipairs({ built.rankEst, built.rankTsc, built.rankBasis }) do
            for slot in pairs(slots) do
                if touched[math.floor(slot / RANK_SPAN)] then
                    slots[slot] = nil
                end
            end
        end
        emptyDone = true
        return true
    end
    local fresh = {}    -- the items a deal was found for in this building: set against the other listings at its end
    local lastTrader = {}   -- while building: the trader an item was last seen at
    -- While building: [item] = its listing that would leave the most, as seven flat arrays by item place (the listing's
    -- place in its scan, stack, price, expiry, seller, trader and margin; `price` says whether there is one), and
    -- `sale`, the one table a judging reads it from (SaleOf). (gsl-lean, 2026-12-08: through 0.51.0 a table an
    -- item, 17,638 at the owner's bench, made at every building and thrown away at its end.)
    local best = { place = {}, stack = {}, price = {}, expiry = {}, seller = {}, trader = {}, margin = {}, sale = {} }
    ---@param item integer
    local function KeepBest(item, position, stack, price, time, seller, traderId, margin)
        best.place[item], best.stack[item], best.price[item], best.expiry[item] = position, stack, price, time
        best.seller[item], best.trader[item], best.margin[item] = seller, traderId, margin
    end
    ---An item's kept listing as a would-be deal is read: { place, stack, price, expiry, seller, trader, margin }, in
    ---the one table `best.sale`, filled anew at each asking (a judging copies what it keeps: RowOf).
    ---@param item integer
    ---@return table
    local function SaleOf(item)
        local sale = best.sale
        sale[1], sale[2], sale[3], sale[4] = best.place[item], best.stack[item], best.price[item], best.expiry[item]
        sale[5], sale[6], sale[7] = best.seller[item], best.trader[item], best.margin[item]
        return sale
    end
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
    -- (And, read here as every record is anyway: what the ones that probably sold went for,
    -- handed to GoneActions, which answers for them. Those are of every trader with such
    -- records but the player's own guilds'; the counts are of the traders whose scans are kept.)
    -- (gsl-lean, 2026-12-08: one number a key, `gk.no`, and every figure of a key in a flat array by that number:
    -- `count` what went (the scalp rule's and the row's), `pace` how fast it went (QueryUtils.PaceAddSale's counts;
    -- through 0.32.0 the newest two times), `sold` its listings gone that count as sales (FinderUtils.SoldOf), `last`
    -- the trader its last counted going was at, and the prices for one of those that count as sales as one list for
    -- every key, linked by `head` (a key's newest) and `after`. Through 0.51.0 these were four tables keyed by the
    -- key's text and a list a key: at the owner's scale 19,400 small tables and three hashes of 19,400 keys, about
    -- 7.5 MB under luajit made at every building and every putting right and thrown away at its end, which the
    -- console gives back slowly or not at all. James, 2026-12-08, on the building's memory: "it shouldn't be trying to
    -- target anything. It should just literally be trying to minimize it as much as possible.")
    -- (Once the scans are read only `no` and `sold` are asked: the rest is let go there, tell.Candidates.)
    local gk = { no = {}, n = 0, count = {}, pace = {}, sold = {}, last = {}, head = {}, after = {}, price = {}, prices = 0 }
    local anyGone = false
    ---@param key string an item key
    ---@return integer its number in this building, made where it has none
    local function KeyNo(key)
        local k = gk.no[key]
        if not k then
            k = gk.n + 1
            gk.n, gk.no[key] = k, k
        end
        return k
    end
    ---A price for one of a listing gone that counts as a sale, for the key's list.
    local function KeepPrice(k, each)
        local at = gk.prices + 1
        gk.prices, gk.price[at], gk.after[at], gk.head[k] = at, each, gk.head[k], at
    end
    -- (p4-garbage, 2026-12-06) A putting right with no scan come or gone (the rows a reading asked about, a
    -- listing bought or found) and no listing written gone since Gone's figures were last set (Gone.FiguresFresh)
    -- reads the records its building read: of them it needs the items it is for alone, and the figures are
    -- those Gone holds. So only those items' keys are taken (`built.cur.onlyKeys`), and Gone's figures are
    -- left as they are. Through 0.35.0 every key's were gathered again and handed over anew, the same
    -- figures: about 0.6 MB of garbage at the owner's scale at every first Market of a UI load. An item
    -- new to the index met by such a putting right (a search adds listings to a scan) has it begun again
    -- reading every key (`built.goneAll`, once).
    local onlyKeys, goneAll = nil, built.goneAll
    built.goneAll = nil
    -- (A store round's putting right with only its keys' gone listings to read (`onlyKeys`) reads only the blocks of gone
    -- records and folded lines that hold a place of those keys: every other gone listing is of another key, passed over
    -- anyway. Made only where the item list's lookup is held, so finding a key's places walks nothing. console-0540.md F1.)
    local goneOnly18, goneOnly15 = nil, nil
    local goneKeyOf = nil   -- the gone walk's lookup of a place's key (below)
    -- (Both made in steps after the items are emptied, a look at the deadline every 100 texts: a batch of 1,000 groups'
    -- keys taken as the builder was made was a step of 17 console ms on the bench: console-0540.md F1.)
    local keysWanted = touched and update.sameScans and not goneAll and GSL.Gone and GSL.Gone.FiguresFresh and GSL.Gone.FiguresFresh()
    local keysDone, keysAt, keysMade = not keysWanted, nil, nil
    local function MakeOnlyKeys(deadlineMs)
        keysMade = keysMade or {}
        local n = 0
        while true do
            local itemText, item = next(byText, keysAt)
            if itemText == nil then
                break
            end
            keysAt = itemText
            if touched[item] then
                keysMade[string.match(itemText, "^[^;]*")] = true
            end
            n = n + 1
            if n >= 100 then
                n = 0
                if GetGameTimeMilliseconds() >= deadlineMs then
                    return false
                end
            end
        end
        onlyKeys = keysMade
        built.cur.onlyKeys = onlyKeys
        if GSL.Store.LookupHeld() then
            -- (The gone walk's lookup becomes one of these keys' places alone: every other place answers false and
            -- no key text is made for it. The walk begins after this, so the closures read this lookup.)
            local places, m, keyOf = only and {} or nil, 0, GSL.GoneUtils.KeysOnly()
            for key in pairs(onlyKeys) do
                m = GSL.Store.KeyPlacesInto(key, tonumber(string.match(key, "^(%d+)")) or 0, keyOf, places, m)
            end
            if places then
                goneOnly18, goneOnly15 = StoreUtils.PlacesTest(places, m, 18), StoreUtils.PlacesTest(places, m, 15)
            end
            goneKeyOf = keyOf
        end
        keysDone = true
        return true
    end
    local scanKept = {}
    for _, traderId in ipairs(ids) do
        scanKept[traderId] = true
        built.cur.traffic[traderId] = Finder.TrafficOf(traderId)
    end
    local ownGuilds = GSL.Gone and GSL.Gone.OwnGuilds() or {}
    -- The sell rate (gsl-demand, 2026-12-07; QueryUtils' "how fast an item sells: the sell rate"): every
    -- listing gone that counts as sold (GoneUtils.LikelySale), at every trader of another guild whose
    -- comparisons stand, its scan kept or dropped, against that trader's own watched hours
    -- (Gone.Demand's figures, by guild). The player's own guilds' traders add nothing here: their sales
    -- are in the ledger. `watched` marks the other guilds' watched traders, for the count of those
    -- that list an item (below, where a trader's first listing of an item is met); `gk.last` is the
    -- trader a key's last counted going was at, so the traders it went from are counted once each
    -- (one number a key while this runs, let go with it).
    local demand = GSL.Gone and GSL.Gone.Demand() or nil
    built.cur.watched = demand and demand.others or {}
    local since = now - GSL.GoneUtils.SALE_DAYS * 86400     -- (the goings the sold figure counts: GoneUtils.NewFigures')
    -- (A going in the packed form names its item by place: its key is looked up once a place. MakeOnlyKeys, above,
    -- puts a lookup of its keys' places alone in its stead where it reads for those keys by the held lookup.)
    goneKeyOf = GSL.GoneUtils.KeyCache()
    -- The listings gone are read a block at a time, the step's deadline read after each (tell.Gone, below: the
    -- building's first phase). Through 0.46.0 every trader's record and every folded line were read here, in the
    -- step that began the building: 19,400 of them at the owner's scale, about 50 ms on the Mac and 180 to 260 ms
    -- in one frame on his console (gsl-hitch; his log of 0.46.0, L20429: "241 ms in its longest frame"; James,
    -- 2026-12-07: "while I'm walking around, the game is kind of chopping up a little bit"). The trader in hand:
    local goneWalk = { at = 0, ids = GSL.Gone and GSL.Gone.GuildIds() or {} }
    local function TakeGone(key, stack, price, goneAt, kind, windowHours)
                local counted, figured, watchedOf, traderId = goneWalk.counted, goneWalk.figured, goneWalk.watchedOf, goneWalk.traderId
                if onlyKeys and not onlyKeys[key] then
                    return
                end
                -- (GoneUtils.AddFigure's test and list, in the building's flat arrays: gsl-lean.)
                if figured and GSL.GoneUtils.CountsAsSale(since, stack, price, goneAt, kind) then
                    -- (Counted as a sale: the confidence figure's, FinderUtils.SoldOf. gsl-miss.)
                    local k = KeyNo(key)
                    KeepPrice(k, price / stack)
                    gk.sold[k] = (gk.sold[k] or 0) + 1
                end
                -- (The rate: one listing one sale whatever its stack, at the middle of its window.)
                if figured and stack >= 1 and GSL.GoneUtils.LikelySale(kind) then
                    local k = KeyNo(key)
                    gk.pace[k] = QueryUtils.PaceAddGoing(gk.pace[k], (now - goneAt) / 3600 + (windowHours or 0) / 2, windowHours, watchedOf and watchedOf.x3, watchedOf and watchedOf.x28,
                        gk.last[k] ~= traderId)
                    gk.last[k] = traderId
                end
                if not counted then
                    return
                end
                -- When it went is known to the stretch between the two scans, and no closer:
                -- for how fast the item sells it counts from that stretch's beginning. Until
                -- 0.28.0 it counted from its end, the later scan: two listings gone between
                -- scans three weeks apart read as "two sales in a day" on the day of the
                -- second scan (found on the user's asking, 2026-12-06: "double-check the
                -- cadence for the how often it sells column").
                -- (One plain function with one item's read, 2026-12-06, part D: GoneUtils.PaceTime.)
                goneAt = GSL.GoneUtils.PaceTime(kind, goneAt, windowHours)
                -- Counted: what may have sold. Not what the player bought himself, nor a listing
                -- its seller put up anew; before 0.20.1 those counted too, so one's own purchase
                -- read as "went between scans" and made the item a scalp candidate.
                if goneAt then
                    local k = KeyNo(key)
                    gk.count[k] = (gk.count[k] or 0) + 1
                    anyGone = true
                    -- (Through 0.37.2 it counted toward a pace's windows here, from its stretch's
                    -- beginning, a costlier one gone with cheaper ones left too, and at the traders
                    -- whose scans are kept alone; the rate, above, took the counts' place. The count of
                    -- what went, `gk.count`, is as it was: the scalp rule's and the row's.)
                end
    end
    -- The lines folded out of them (of other guilds' stores, whichever trader): a line's goings
    -- at the middle of its span, its likely sales as its middle price as often as they were.
    -- (Read a block of lines at a time, as Gone.EachLine reads them, with its span's stretch: goneWalk.from, .to.)
    local function TakeLine(place, goings, sales, middle)
            local key = goneKeyOf[place]
            if not key or (onlyKeys and not onlyKeys[key]) then
                return
            end
            local at = GSL.GoneUtils.LineTime(goneWalk.from, goneWalk.to, now)
            -- (GoneUtils.AddLineFigure's test and list, in the building's flat arrays: gsl-lean.)
            if GSL.GoneUtils.LineCountsAsSales(since, sales, middle, at) ~= 0 then
                -- (Counted as sales, every likely sale the line holds: the confidence figure's and the
                -- price rule's count, FinderUtils.SoldOf. The merge of 0.33.7 with the storage rework.)
                local k = KeyNo(key)
                for _ = 1, sales do
                    KeepPrice(k, middle)
                end
                gk.sold[k] = (gk.sold[k] or 0) + sales
            end
            if goings > 0 then
                local k = KeyNo(key)
                gk.count[k] = (gk.count[k] or 0) + goings
                anyGone = true
            end
            -- (The rate: a line's likely sales, of no trader, against the traders' average watched hours.)
            if sales > 0 then
                local k = KeyNo(key)
                gk.pace[k] = QueryUtils.PaceAddGoneLine(gk.pace[k], sales, (now - at) / 3600, demand and demand.meanX28)
            end
    end
    ---The building's first phase: every trader's record of listings gone, then every block of their folded lines, a
    ---block at a time until the deadline; true once all are read. What a block reads stands whatever comes between two
    ---frames: a listing found gone meanwhile is read where its block is still ahead (a building's figures are of the
    ---moment it reads them, as its scans are).
    ---@param deadlineMs integer
    ---@return boolean done
    function goneWalk.Run(deadlineMs)
        local G = GSL.GoneUtils
        while goneWalk.ids do
            if goneWalk.next then
                local block, goneKeys = goneWalk.next()
                if block then
                    if not (goneKeys and goneOnly18 and not goneOnly18(block)) then
                        G.Each(block, TakeGone, goneKeys)
                    end
                    if GetGameTimeMilliseconds() >= deadlineMs then
                        return false
                    end
                else
                    goneWalk.next = nil
                end
            else
                goneWalk.at = goneWalk.at + 1
                local traderId = goneWalk.ids[goneWalk.at]
                if not traderId then
                    goneWalk.ids = nil
                else
                    goneWalk.counted, goneWalk.figured = scanKept[traderId] == true, not ownGuilds[traderId]
                    goneWalk.watchedOf, goneWalk.traderId = demand and demand.traders[traderId] or nil, traderId
                    goneWalk.next = G.EachBlock((goneWalk.counted or goneWalk.figured) and GSL.Gone.Record(traderId) or nil, goneKeyOf)
                end
            end
        end
        if not goneWalk.spans then
            -- (The spans in Gone.EachLine's order, a handful of days and weeks: their blocks are read below.)
            goneWalk.spans, goneWalk.span, goneWalk.block = {}, 1, 0
            if GSL.Gone and GSL.Gone.EachLine then
                G.EachSpan(GSL.Gone.Lines(), function(span, number, blocks)
                    goneWalk.spans[#goneWalk.spans + 1] = { span, number, blocks }
                end)
            end
        end
        while goneWalk.spans[goneWalk.span] do
            local entry = goneWalk.spans[goneWalk.span]
            goneWalk.block = goneWalk.block + 1
            local block = entry[3][goneWalk.block]
            if block then
                if goneWalk.block == 1 then
                    goneWalk.from, goneWalk.to = GSL.Gone.LineSpan(entry[1], entry[2], now)
                end
                if not (goneOnly15 and not goneOnly15(block)) then
                    G.EachLine(block, TakeLine)
                end
                if GetGameTimeMilliseconds() >= deadlineMs then
                    return false
                end
            else
                goneWalk.span, goneWalk.block = goneWalk.span + 1, 0
            end
        end
        gk.last = nil      -- (asked only while the listings gone are read: let go now. gsl-lean)
        -- A key's prices, read into one list a building, emptied past their count (`G.Middle` sorts it in place).
        local list = {}
        local function ListOf(k)
            local size, at = 0, gk.head[k]
            while at do
                size = size + 1
                list[size], at = gk.price[at], gk.after[at]
            end
            for index = #list, size + 1, -1 do
                list[index] = nil
            end
            return list
        end
        if GSL.Gone and not onlyKeys then
            -- (GoneUtils.EndFigures' figures, by key: the middle of each key's prices, of every key with one.)
            -- (Fifty keys between two looks at the deadline: every key's in one step was 35 console ms on the bench, the
            -- longest step of a store round that reads every scan's figures anew: console-0540.md F1.)
            local figures = goneWalk.figures or {}
            goneWalk.figures = figures
            local key, n = goneWalk.figKey, 0
            while true do
                local k
                key, k = next(gk.no, key)
                if key == nil then
                    break
                end
                if gk.head[k] then
                    figures[key] = G.Middle(ListOf(k))
                end
                n = n + 1
                if n >= 50 then
                    n = 0
                    if GetGameTimeMilliseconds() >= deadlineMs then
                        goneWalk.figKey = key
                        return false
                    end
                end
            end
            goneWalk.figures, goneWalk.figKey = nil, nil
            GSL.Gone.SetFigures(figures)
        end
        -- (2026-12-06, sales-first: and the prices themselves, by key, for the median of each item's known
        -- sales as it is first met (Estimator): held while building, on `cur`, which goes at its end. Asked by
        -- key, a key with prices answers them in the one list above, which the Estimator reads at once and keeps
        -- not: gsl-lean.)
        built.cur.goneP = setmetatable({}, { __index = function(_, key)
            local k = gk.no[key]
            return k and gk.head[k] and ListOf(k) or nil
        end })
        goneWalk.spans = {}
        return true
    end
    -- What the listings say an item goes for (the user, 2026-12-05: "it said it goes for 867 or
    -- 829, which is the TSC average, but there's tons of listings for it at 700 ... Just make
    -- sure we're using the correct comparison"): where CROWD listings of it over every scan lie
    -- under its average, the CROWD-th cheapest of them is what it goes for (FinderUtils.Going):
    -- one or two cheap listings are deals, three are the price. While building: each item's
    -- cheapest three under its average.
    -- Superseded 2026-12-06 by the price from current listings first (FinderUtils, "the price:
    -- current listings first"; the user: "the price and fair price sometimes don't seem to take
    -- into account all the current listings that we've seen, especially the lower-priced
    -- listings. If there's a lot of them, it should definitely affect the fair price and the
    -- price"): an item's current listings are counted whatever they ask, and the cheapest
    -- three kept are of those, not only of the ones under its average.
    local low1, low2, low3 = {}, {}, {}
    local recount = {}      -- while building: items whose average changed after listings of theirs were read: counted anew
    -- The items whose cheapest three do not settle their price (`bandCheck`): the quarter mark
    -- of their line lies past its third (over twelve current listings), or their bargains are
    -- set aside. Their line's cheapest few are kept in the pass that counts (built.cur.line).
    -- (Through 2026-12-05: where the third cheapest was a bargain itself, the cheapest three
    -- between half the average and the average.)
    local bandCheck = {}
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
    ---A current listing of an item its listings alone price (no average of its own, no TSC price and fewer than
    ---MIN_SOLD known sales: FinderUtils.ListingsAlone of `goes`, the average the listing is set against, TSC's
    ---included, and the item's SoldOf count, of a level its item's) that
    ---had stood unsold for days (FinderUtils.Unsold) is a ceiling, not evidence of value: kept as the most the item's
    ---price may be (`cur.cap`) and taken no further, no part of its line, its count or its weight (gsl-writconf,
    ---2026-12-07; FinderUtils, "listings left unsold").
    ---@param item integer the item; or a level's place made negative
    ---@param each number
    ---@param weight number the listing's (FinderUtils.WeightAt)
    ---@param goes number|nil the figure the listing is set against: the item's (or its level's) average
    ---@return boolean the listing is a ceiling and counts no further
    local function Unsold(item, each, weight, goes)
        if goes or not FinderUtils.Unsold(weight) then
            return false
        end
        local of = item > 0 and item or math.floor(-item / RANK_SPAN)
        if not FinderUtils.ListingsAlone(goes, false, FinderUtils.SoldOf(sales[of], gk.sold[gk.no[string.match(text[of] or "", "^[^;]*")] or 0])) then
            return false
        end
        local cap = built.cur.cap
        if not cap[item] or each < cap[item] then
            cap[item] = each
        end
        return true
    end
    ---A listing of an item's level as the scans are read: counted where it is current
    ---(FinderUtils.IsCurrent, against what the item goes for by its averages), with the
    ---bargains among them and the cheapest three. Without a price: what was counted of the
    ---item is let go (it is counted anew).
    ---(2026-12-06: a level of gear of several kinds other than its item's own is counted as an
    ---item is, under its level's place made negative, -(item * RANK_SPAN + rank), against its
    ---level's average: the levels' count pass, tell.CountLevel.)
    ---@param item integer the item; or a level's place made negative
    ---@param each number|nil
    ---(2026-12-06, part G: and what they weigh, each by its age and its trader's traffic.)
    ---@param scanAt integer|nil when the scan that holds the listing ended
    ---@param expiry integer|nil when the listing runs out
    ---@param traffic number|nil its trader's (Finder.TrafficOf); nil: average
    local function Crowded(item, each, scanAt, expiry, traffic)
        local cur = built.cur
        if not each then
            low1[item], low2[item], low3[item], cur.n[item], cur.b[item] = nil, nil, nil, nil, nil
            cur.line.Drop(item)
            cur.w[item], cur.wb[item], cur.cap[item] = nil, nil, nil
            return
        end
        local goes
        if item > 0 then
            goes = est[item] or nil
        else
            goes = built.rankEst[-item]
        end
        if not FinderUtils.IsCurrent(each, scanAt, expiry, goes, cur.clock) then
            return
        end
        local weight = FinderUtils.WeightAt(FinderUtils.AgeOf(scanAt, expiry), traffic, each, goes)     -- (sales-first: one above the figure)
        if Unsold(item, each, weight, goes) then
            return
        end
        cur.n[item], cur.w[item] = (cur.n[item] or 0) + 1, (cur.w[item] or 0) + weight
        if goes and each < goes * MarketUtils.BARGAIN_SHARE then
            cur.b[item], cur.wb[item] = (cur.b[item] or 0) + 1, (cur.wb[item] or 0) + weight
        end
        KeepLowest(low1, low2, low3, item, each)
    end
    ---The scans read once more: a current listing of an item whose cheapest three do not settle
    ---its price. Kept: the cheapest `want` of its line from `floor` up (its bargains left out
    ---where they are set aside); of an item counted anew, whose line is known only at the end,
    ---its cheapest whatever they ask. Never more than FinderUtils.LINE_MAX of one item
    ---(KeepLine): an item of thousands of listings costs bounded work and memory.
    ---@param item integer
    ---@param each number
    ---@param expiry integer
    local function Banded(item, each, expiry)
        local cur = built.cur
        local goes
        if item > 0 then
            goes = est[item] or nil
        else
            goes = built.rankEst[-item]     -- a level of gear (Crowded)
        end
        if not FinderUtils.IsCurrent(each, cur.at, expiry, goes, cur.clock) then
            return
        end
        -- (Each kept with its weight beside it: the quarter mark lies where a quarter of the line's weight is reached. Part G.)
        local weight = FinderUtils.WeightAt(FinderUtils.AgeOf(cur.at, expiry), cur.tr, each, goes)
        if Unsold(item, each, weight, goes) then
            return
        end
        local line = cur.line
        line.Begin(item)    -- (a line from here, whether a price is kept or not: Going reads it so)
        local want = cur.want[item]
        if not want then
            line.Keep(item, each, FinderUtils.LINE_MAX, weight)
        elseif each >= cur.floor[item] then
            line.Keep(item, each, want, weight)
        end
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
        local _estimate, _fast, sold, soldSecond, soldNewest, _goes, guildGoes, went, _hasTsc, _tscGoes, tsc = estimateOf(position)
        local goes = DealsUtils.Lowest(tsc, guildGoes, went)
        Level(item, itemText, goes, tsc)
        if sold > sales[item] then
            sales[item] = sold
        end
        local second = soldSecond
        local key = string.match(itemText, "^[^;]*")
        if anyGone then
            local goneCount = gk.count[gk.no[key] or 0]
            if goneCount then
                built.gone[item] = (built.gone[item] or 0) + goneCount
            end
        end
        -- (The rate: the guilds' sales and the listings gone that count as sold, whichever is known.)
        second = QueryUtils.PaceSum(soldSecond, gk.pace[gk.no[key] or 0])
        -- (The fastest kind's pace: the rates are compared by the step they say, each with the item's
        -- own count of the traders that list it, which stays the item's.)
        second = QueryUtils.PaceTake(second, built.pace[item])
        if second and (not built.pace[item] or DealsUtils.Tier(second) > DealsUtils.Tier(built.pace[item])) then
            built.pace[item] = second
        end
    end

    local phase = "gone"    -- (then "read", "judge", "count", "rank", "done")
    local candidates, judged, at, deals, over = nil, 0, 0, 0, 0
    local countCursor, countItems, crowded, lowered = nil, nil, 0, 0
    -- What is counted of the other listings of each deal found in this building (FinderUtils.NewListed's), in flat arrays
    -- by the deal's place in `fresh` (`at` [item] = that place: FinderUtils.NewListedSet). (gsl-lean, 2026-12-08: through
    -- 0.51.0 three tables a deal, some 6,600 at the owner's bench, thrown away at the building's end.)
    local listedOf = FinderUtils.NewListedSet()
    local listedSkip = 0    -- the player's place among the sellers of the scan being counted

    -- (built.cur.readRest, .readRestAt: a block read in part when the step's deadline came, and where its rest begins;
    -- on `cur`, not two upvalues more: Read holds 57 of Lua 5.1's 60)
    local function Read(deadlineMs)
        if not pieceNames then
            pieceNames, pieceSignatures = PieceNames()
        end
        for _ = 1, BLOCKS_PER_FRAME do
            -- (a block begun in the step before: the rest of it, the scan in hand unchanged)
            local traderId, block = current, built.cur.readRest
            if not block then
                traderId, block = QueryUtils.NextBlock(cursor, Scan.Record)
            end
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
                state = { items = Scan.ItemsOf(record), estimateOf = Estimator(record, pieceNames, pieceSignatures, found, rule.fastSales, true, built.cur.goneP, true), skip = Scan.SellerPlace(record, me),
                    itemOf = itemOfShared, at = record.at or 0, traffic = built.cur.traffic[traderId] }
            end
            -- One function a building for every block's sales, not one a block: it reads the scan in
            -- hand off `state` and `current` (the scan's trader). Made a block, it was a closure of some
            -- fifty upvalues a block, about 0.6 MB a walk of the owner's scans, and the putting right
            -- of a reading's rows walks them again (p4-garbage, 2026-12-06).
            local readSale = built.cur.readSale
            if not readSale then
              readSale = function(position, stack, price, time, seller)
                local items, itemOf, estimateOf, skip, traderId = state.items, state.itemOf, state.estimateOf, state.skip, current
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
                                if built.cur.onlyKeys and not built.cur.onlyKeys[string.match(itemText, "^[^;]*")] then
                                    -- (Its gone listings were not read: begun again reading every key's. p4-garbage)
                                    built.goneAll = true
                                    Adjusted(built, item)
                                end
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
                        local estimate, _fast, sold, soldSecond, soldNewest, goes, _guildGoes, _went, hasTsc, tscGoes, lowHere, _anchor, tscAside = estimateOf(position)
                        -- (TSC's figure itself where it is set aside: an item nothing else prices stays priced by it. Sales-first part 2.)
                        built.cur.tsc[item] = hasTsc or (tscAside and tscGoes) or nil
                        built.cur.low[item] = lowHere or false
                        -- Gear whose first kind has no average may get one from a kind met later: its cheapest listing is kept for then.
                        unbound[item] = (not estimate and FinderUtils.GearName(itemText) ~= nil) or nil
                        -- `upper` (an upper bound) picks the would-be deals; `est` is what the
                        -- item goes for: the Goes For column, the price bands, the scalp rule.
                        upper[item], est[item], sales[item] = estimate, goes, sold
                        count[item], units[item], total[item], traders[item] = 0, 0, 0, 0
                        local second = soldSecond
                        local key = string.match(itemText, "^[^;]*")
                        if anyGone then
                            local goneCount = gk.count[gk.no[key] or 0]
                            if goneCount then
                                built.gone[item] = goneCount
                            end
                        end
                        -- Its sell rate (DealsUtils.Tier says the word): the guilds' sales and the listings gone
                        -- that count as sold. The traders that list it are counted as they are met, below.
                        -- (Through 0.37.2 counts back from now, and before 0.33.0 its second-newest sale's time.)
                        built.pace[item] = QueryUtils.PaceCounted(QueryUtils.PaceSum(soldSecond, gk.pace[gk.no[key] or 0]))
                    end
                    if gear then
                        if kinds[item] == nil then
                            -- A second kind of the name: the item, one kind's until now, is the gear's.
                            -- Its first kind's averages are in its figures; TSC's lowest for it joins them.
                            local firstText = text[item]
                            kinds[item], folded[firstText] = 1, true
                            -- (Its lowest of TSC's as its first listing's reading had it; looked up only where that was not this building's.)
                            local tsc = built.cur.low[item]
                            if tsc == nil then
                                local itemId, _level, quality = StoreUtils.ItemNumbers(firstText)
                                tsc = itemId and TscLowestOf(itemId, quality) or nil
                                -- (By TSC's trust as the Estimator decides it, with no evidence: gear has none. Live-price part 2.)
                                if tsc and FinderUtils.TscPart(firstText, tsc, nil) then
                                    tsc = nil
                                end
                            end
                            tsc = tsc or nil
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
                local took = nil    -- the listing is now the item's cheapest (true) or its rival (false): where it is is kept below, where it would be a deal (found in review, 2026-12-06)
                if not lo[item] or each < lo[item] then
                    -- (The cheapest until now may be the one that leaves more: its rival. 0.32.0, FinderUtils.Undercut.)
                    FinderUtils.Undercut(built, item, stack, built.rivals)
                    lo[item], built.loAt[item] = each, traderId
                    built.loStack[item] = stack
                    built.loEnds[item] = time
                    took = true
                    if kinds[item] and text[item] ~= items[position] then
                        -- Gear's item is its cheapest listing's kind, and its figure that kind's
                        -- level's. (Through 0.31.0 its row was that kind's too; from 0.32.0 the
                        -- row is the kind of the listing that leaves the most: the rank pass.)
                        text[item] = items[position]
                        Level(item)
                    end
                elseif stack > (built.loStack[item] or stack) then
                    -- No cheaper, and of more: it may leave more than the cheapest (FinderUtils.Rival).
                    -- (Gear of several kinds with such a one has its rival found by the rank pass, each listing against its own level's figure.)
                    if FinderUtils.Rival(built.rivals, item, each, price, stack, traderId, time) then
                        took = false
                    end
                end
                if not soonest[item] or time < soonest[item] then
                    soonest[item] = time
                end
                if OfItsLevel(item, items[position]) then
                    Crowded(item, each, state.at, time, state.traffic)
                end
                if lastTrader[item] ~= traderId then
                    lastTrader[item], traders[item] = traderId, traders[item] + 1
                    -- (The sell rate is shared out over the watched traders of other guilds that list the item: QueryUtils.PaceWait.)
                    if built.pace[item] and built.cur.watched[traderId] then
                        built.pace[item] = QueryUtils.PaceCarry(built.pace[item])
                    end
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
                    local kept = best.price[item]
                    if not kept or each < kept / best.stack[item] then
                        KeepBest(item, position, stack, price, time, seller, traderId, nil)
                    end
                elseif estimate then
                    local margin = DealsUtils.Margin(price, stack, estimate, KEEP_SHARE)
                    if margin >= floorKeep and margin >= DealsUtils.Floor(sales[item], rule) then
                        if took ~= nil then
                            -- (It may be the one that represents the item, with no deal held of the item at the end: tell.Ranks, JudgeRep.)
                            FinderUtils.Spot(built.rivals, item, took, position, time, seller)
                        end
                        local kept = best.price[item]
                        -- (Gear's bound falls as its kinds are read, so its margins do not compare: the cheapest.)
                        if not kept or (kinds[item] and each < kept / best.stack[item]) or (not kinds[item] and margin > best.margin[item]) then
                            KeepBest(item, position, stack, price, time, seller, traderId, margin)
                        end
                    end
                end
              end
              built.cur.readSale = readSale
            end
            if update and cursor.t0 then
                -- A putting right (the Market's, a store round's batch) looks at its deadline every 12 listings: a block of
                -- 120 listings each met first in a batch (its estimate, its gear) was 20 to 35 console ms in one step on
                -- the bench, the add-on's step budget 12 (console-0540.md F1). The rest of the block is read next step.
                local at, last = built.cur.readRestAt or 1, #block - 14
                while at <= last do
                    local to = math.min(last, at + 11 * 15)
                    StoreUtils.EachPackedRange(block, readSale, cursor.t0, at, to)
                    at = to + 15
                    if at <= last and GetGameTimeMilliseconds() >= deadlineMs then
                        built.cur.readRest, built.cur.readRestAt = block, at
                        return false
                    end
                end
                built.cur.readRest, built.cur.readRestAt = nil, nil
            else
                StoreUtils.EachSale(block, readSale, cursor.t0)
            end
            if GetGameTimeMilliseconds() >= deadlineMs then
                break
            end
        end
        if onProgress then
            onProgress(SHARE.read * math.min(1, cursor.read / totalBlocks))
        end
        return false
    end

    -- A judging that would ask the game about an item it has no answers of waits for a view (P2).
    local askTrader, waiting = update and update.askTrader or nil, 0
    -- (Decided from the listing's item text, before its row is made: a row made for a judging that then
    -- waits was garbage, about 0.5 KB a would-be deal, and the building's largest share of it. The review
    -- of 0.35.0, S1; through 0.36.2 RowOf(sale) came first and Waits read the row's key.)
    ---@param sale table the listing, as a would-be deal is kept: { item, stack, price, expiry, seller, traderId }
    ---@return boolean waits the listing is not judged now: its item is noted, and a view that shows its row asks
    local function Waits(item, sale)
        if askTrader and sale[6] == askTrader then
            return false
        end
        local record = Scan.Record(sale[6])
        local key = record and StoreUtils.KeyOfItem(Scan.ItemsOf(record)[sale[1]])
        if not key or KnownToJudge(key) then
            return false
        end
        if not built.wait[item] then
            built.wait[item] = key
            waiting = waiting + 1
        end
        return true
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
        local sale = SaleOf(item)
        local gear = kinds[item] ~= nil
        -- (2026-12-06, sales-first: an item anchored on its known sales goes for their median, which it
        -- was given when first met; it is judged against that, and keeps it.)
        local anchor = FinderUtils.Anchored(text[item], FinderUtils.SoldOf(sales[item], gk.sold[gk.no[string.match(text[item], "^[^;]*")] or 0])) and est[item] or nil
        local itemId, _level, quality = StoreUtils.ItemNumbers(text[item])
        if not gear and not anchor and type(built.cur.tsc[item]) ~= "number" and itemId and ownQuality[itemId] then
            local exact = Tsc.Averages(itemId, quality, SalePlace(sale))
            if not exact or DealsUtils.Margin(sale[3], sale[2], exact, KEEP_SHARE) < floorKeep then
                est[item] = exact or false
                return
            end
        end
        if Waits(item, sale) then
            return
        end
        local row = RowOf(sale)
        judged = judged + 1
        if not row then
            return
        end
        local margin, marginTsc, marginGuild, tsc, guild, guildSales, second, went, marginWent = Judge(row)
        if type(built.cur.tsc[item]) == "number" then
            -- (TSC's figure set aside: it takes no part in the judging either. Sales-first part 2.)
            tsc = nil
            margin, marginTsc, marginGuild, marginWent = DealsUtils.Judge(row.price, row.stack, nil, guild, guildSales, KEEP_SHARE, went)
        end
        local low = gear and tscLow[item] or nil
        if low and (not tsc or low < tsc) then
            -- Gear: TSC's average is the lowest for any kind of it, not this kind's.
            tsc = low
            margin, marginTsc, marginGuild, marginWent = DealsUtils.Judge(row.price, row.stack, tsc, guild, guildSales, KEEP_SHARE, went)
        end
        -- Judged in full, what it goes for is known for certain: the lowest of the averages
        -- there are (the guilds' from MIN_GUILD_SALES sales; what listings of it probably sold
        -- for), in place of the index's own reckoning.
        local guildCounts = guild and (guildSales or 0) >= DealsUtils.MIN_GUILD_SALES and guild or nil
        local goes = DealsUtils.Lowest(tsc, guildCounts, went) or false
        if anchor then
            goes, margin = anchor, DealsUtils.Margin(row.price, row.stack, anchor, KEEP_SHARE)
        end
        -- (Gear keeps the lower figure another kind gave it, also where this kind gives none.)
        if not (gear and est[item] and (not goes or est[item] < goes)) then
            est[item] = goes
        end
        if margin and margin >= DealsUtils.Floor(guildSales, rule) then
            row.margin, row.marginTsc, row.marginGuild, row.marginWent = margin, marginTsc, marginGuild, marginWent
            row.fromGuild = marginGuild ~= nil and margin == marginGuild
            row.fromWent = (not row.fromGuild and marginWent ~= nil and margin == marginWent) or nil
            row.average = anchor or row.fromGuild and guild or row.fromWent and went or tsc
            row.sales, row.fast = guildSales, DealsUtils.Fast(guildSales, rule)
            row.tier = DealsUtils.Tier(second, GetTimeStamp())
            built.deal[item] = row
            fresh[#fresh + 1] = item
            deals = deals + 1
        elseif not gear then
            LearnOwnQuality(row)
        end
    end

    ---The listing that represents an item (FinderUtils.Represent) where the rank pass found it,
    ---it is another than the one judged for the item, and no deal is held of the item: judged in
    ---full as a would-be deal is, so that a row's gold is its own listing's (0.32.0). Gear's
    ---deal is judged on its cheapest listing (IndexBuilder's step), and a piece of another level
    ---that leaves more against its own level's figure was judged by nothing.
    ---@param item integer
    ---@param sale table the listing, as a would-be deal is kept; its margin against `goes` in it
    ---@param goes number what the listing's level goes for
    ---@param slot integer|nil its level's place in the levels' figures, where that is another level than the item's cheapest listing's
    ---@return boolean|nil false where it is not judged now: it waits for a view (P2)
    local function JudgeRival(item, sale, goes, slot)
        if Waits(item, sale) then
            return false
        end
        local row = RowOf(sale)
        if not row then
            return
        end
        judged = judged + 1
        local margin, marginTsc, marginGuild, tsc, guild, guildSales, second, went, marginWent = Judge(row)
        local low = kinds[item] and (slot and built.rankTsc[slot] or (not slot and tscLow[item])) or nil
        if low and (not tsc or low < tsc) then
            -- Gear: TSC's average is the lowest for any kind of it of the level, not this kind's (JudgeOne).
            tsc = low
            margin, marginTsc, marginGuild, marginWent = DealsUtils.Judge(row.price, row.stack, tsc, guild, guildSales, KEEP_SHARE, went)
        end
        -- (An item its listings lifted, or priced with no average by five or more: a deal by its price
        -- alone, whatever its averages say, as a trader's results judge it. 2026-12-06, part C; tell.Widen.)
        local how, average, anchored, tscAside = FinderUtils.MadeBy(built.avg[item], traders[item])
        if tscAside and not slot then
            -- (TSC's figure set aside: no part in the judging. Sales-first part 2.)
            margin, marginTsc, marginGuild, marginWent = DealsUtils.Judge(row.price, row.stack, nil, guild, guildSales, KEEP_SHARE, went)
        end
        local widen = not slot and not kinds[item] and est[item] and how == "listed" and (average == nil or est[item] > average)
        if anchored and not slot and est[item] then
            -- (2026-12-06, sales-first: an item anchored on its known sales is judged against their
            -- median, which its price is at or under, not against the lowest of its averages.)
            margin = DealsUtils.Margin(row.price, row.stack, average or est[item], KEEP_SHARE)
        end
        if not margin and not widen then
            return
        end
        -- Judged in full, what another level goes for is known for certain where that is less.
        -- (The item's own figure has had its judging and its listings' say: it stands.)
        -- (2026-12-06: only where the level's price is its average; where its current listings
        -- made the price, lower or higher, the rule's figure stands. And the level's price with
        -- it, so that what reads the level reads what its row says.)
        local certain = DealsUtils.Lowest(tsc, guild and (guildSales or 0) >= DealsUtils.MIN_GUILD_SALES and guild or nil, went)
        if slot and certain and certain < goes and FinderUtils.MadeBy(nil, built.rankBasis[slot]) == "average" then
            goes = certain
            built.rivalGoes[item], built.rankEst[slot] = goes, goes
        end
        local leaves, floor = DealsUtils.Margin(row.price, row.stack, goes, KEEP_SHARE), DealsUtils.Floor(guildSales, rule)
        local _each, stack, trader, _margin, price = FinderUtils.Represent(built, item, KEEP_SHARE)
        if (not widen and margin < floor) or leaves < floor or not (trader == row.trader and stack == row.stack and price == row.price) then
            return      -- no deal by the judging, or by what its row says it goes for; or, set against the lesser figure, it represents the item no longer
        end
        row.margin, row.marginTsc, row.marginGuild, row.marginWent = leaves, marginTsc, marginGuild, marginWent
        row.fromGuild = marginGuild ~= nil and margin == marginGuild
        row.fromWent = (not row.fromGuild and marginWent ~= nil and margin == marginWent) or nil
        row.average = goes
        row.fromListed = how ~= "average"     -- (review R1 of 0.33.0, finding 6: FinderUtils.MadeBy's word, as the fresh rows have it)
        row.sales, row.fast = guildSales, DealsUtils.Fast(guildSales, rule)
        row.tier = DealsUtils.Tier(second, GetTimeStamp())
        -- (Such a deal is not among `fresh`: the count pass is over, so it is not set against
        -- the item's other listings, and its `others`, `othersUnder` and `otherLow` stay nil
        -- where a deal the bound picked has them. The two that read them, the old Deals view's
        -- Others cell and a deal's words, leave them out where they are nil. Found in review,
        -- 2026-12-06.)
        built.deal[item] = row
        deals = deals + 1
    end

    -- The last of a building: what an item's current listings say it goes for takes the place
    -- of its average where they say another figure, lower or higher, or where it has none; and
    -- a deal is a deal against that. (Through 2026-12-05 only where they said less.)
    ---The sales known of an item: the guilds' in the Days counted and its listings that probably
    ---sold. Its confidence counts them, and the price rule (with FinderUtils.MIN_SOLD or more the
    ---listings lift its price no higher than its third cheapest; 2026-12-06, fair-price).
    ---@param item integer
    ---@return integer
    local function Sold(item)
        -- (One count for the price rule and the confidence figure: FinderUtils.SoldOf, the guilds'
        -- sales plus the listings gone that count as sales, GoneUtils.CountsAsSale. gsl-fair + gsl-miss.)
        return FinderUtils.SoldOf(sales[item], gk.sold[gk.no[string.match(text[item], "^[^;]*")] or 0])
    end

    ---An item's price is settled: how it was made and its confidence figure are packed into the
    ---number kept of its traders (FinderUtils.PackBasis), with whether TSC has an average of it.
    ---@param item integer
    ---@param how string "average", "listed" or "few"
    ---@param goes number|nil its average, of its own or TSC's (FinderUtils.Confidence; gsl-writconf); nil: none
    local function Settled(item, how, goes)
        local cur = built.cur
        local hasTsc = (kinds[item] and tscLow[item] ~= nil) or cur.tsc[item] == true
        -- Sales seen or inferred: the guilds' sales of it in the Days counted, and listings of it
        -- that probably sold (every record kept): what the index has in hand of each.
        -- (The current listings by their weight, part G: what they weigh together, cur.w.)
        local sold = FinderUtils.SoldOf(sales[item], gk.sold[gk.no[string.match(text[item], "^[^;]*")] or 0])
        -- (TSC's figure set aside, sales-first part 2, keeps its mark below for the TSC Price line, and is never the
        -- price by itself (gsl-pricebits, 2026-12-07): the owner was told at 00:26, and did not object, that "an item
        -- in your scans whose only price evidence is an \"(any kind)\" TSC figure ... shows no Fair Price"; his words,
        -- 2026-12-06: "sometimes the TSC data can be incorrect, so we'll need to account for that, surely". Through
        -- 0.37.2, where nothing else priced the item, it stayed priced by that figure, with low confidence.)
        local aside = type(cur.tsc[item]) == "number" and cur.tsc[item] or nil
        local figure = est[item] and count[item] > 0 and FinderUtils.Confidence(cur.w[item] or 0, sold, hasTsc, goes) or nil
        -- (And whether its price is anchored on its known sales: JudgeRival judges it against them. Sales-first.)
        traders[item] = FinderUtils.PackBasis(traders[item], figure, how, hasTsc, FinderUtils.Anchored(text[item], sold),
            aside and (FinderUtils.TscGeneric(text[item]) and "generic" or "apart") or nil)
    end

    ---Every level of gear of several kinds read has its price by the one rule (2026-12-06; the
    ---plan's S4; the user, 2026-12-06: "the price and fair price sometimes don't seem to take into
    ---account all the current listings that we've seen, especially the lower-priced listings"):
    ---its own current listings (counted under its place made negative: tell.CountLevel) against
    ---its own average. From here `rankEst` holds the price of each level but the item's own, and
    ---`rankBasis` how it was made and its confidence figure. The level of the item's cheapest listing is the item's own:
    ---its price is `est`, settled above. (Through part A only that level had the rule; every
    ---other kept its average, and its listings were weighed by the third cheapest under it.)
    ---(As three passes over the items, a slice a step: Going's, below.)
    ---@return table[] passes (tell.Then)
    local function Levels()
        local cur, rankEst, rankBasis, rankTsc = built.cur, built.rankEst, built.rankBasis, built.rankTsc
        -- (The item's own level, its cheapest listing's: its price is the item's `est` and its
        -- basis is packed with the item's traders, where PriceAt reads them; its slot of `rankEst`
        -- keeps that level's average, which nothing reads after the building.)
        -- The other levels with current listings: priced by them as an item is.
        return { over = cur.n, each = function(key, n)
            if key < 0 then
                local slot = -key
                local item = math.floor(slot / RANK_SPAN)
                local average = rankEst[slot]
                local got, gw = cur.line.Read(key)
                local going, how = nil, nil
                if got then
                    going, how = FinderUtils.PriceOfKept(got, n, cur.b[key] or 0, average, gw, cur.w[key], cur.wb[key], nil, Sold(item))
                end
                if cur.cap[key] then
                    going, how = FinderUtils.UnderUnsold(going, how, cur.cap[key])     -- (its listings left unsold for days: a ceiling. gsl-writconf)
                end
                if not (how == "few" or (how == "listed" and going ~= average)) then
                    going, how = average, "average"
                end
                local hasTsc = rankTsc[slot] ~= nil
                rankEst[slot] = going
                rankBasis[slot] = going and FinderUtils.PackBasis(0, FinderUtils.Confidence(cur.w[key] or n, Sold(item), hasTsc, average), how, hasTsc) or nil
            end
        end },
        -- Those whose current listings were all left unsold for days, priced by listings alone: the cheapest of them,
        -- the most they go for (FinderUtils.UnderUnsold; gsl-writconf). (Its own pass, before the next, which skips a
        -- level this one priced.)
        { over = cur.cap, each = function(key, cap)
            if key < 0 and not cur.n[key] then
                local slot = -key
                rankEst[slot] = cap
                rankBasis[slot] = FinderUtils.PackBasis(0, FinderUtils.Confidence(0, Sold(math.floor(slot / RANK_SPAN)), false, nil), FinderUtils.FEW, false)
            end
        end },
        -- And those with none current: their average, where they have one.
        { over = rankEst, each = function(slot, average)
            local item = math.floor(slot / RANK_SPAN)
            if kinds[item] and (not touched or touched[item]) and not rankBasis[slot] and slot ~= item * RANK_SPAN + RankOf(text[item]) then
                local hasTsc = rankTsc[slot] ~= nil
                rankBasis[slot] = FinderUtils.PackBasis(0, average and FinderUtils.Confidence(0, Sold(item), hasTsc, average) or nil, "average", hasTsc)
            end
        end }
    end

    ---(gsl-hitch, 2026-12-07) Every item's price settled, as passes a slice of items a step (tell.Then), the step's
    ---deadline read between slices. Through 0.46.0 one call in one step: at the owner's scale 30 to 70 ms on the Mac,
    ---three to four times that in one frame on his console (his log of 0.46.0, L20416: "the market's table ... 246 ms
    ---in its longest frame"). The passes run in this order, each to its end before the next, as the loops did.
    ---@return table[] passes
    local function Going()
        -- `avg` keeps the average of an item its listings priced at another figure, and the
        -- number packed with its traders says how it was made (FinderUtils.MadeBy): together they
        -- give the average back when a putting right finds none of its listings left (found in
        -- review, 2026-12-05: the lowered figure outlived the listings it was of).
        local avg, cur = built.avg, built.cur
        local own, unsold, rest = Levels()
        -- (gsl-writconf: one whose current listings were all left unsold for days, priced by listings alone, goes for
        -- the cheapest of them at the most, and that is its price: FinderUtils.UnderUnsold.)
        local function Rest(item)
            if cur.n[item] then
                return
            end
            local cap = cur.cap[item]
            if cap then
                avg[item], est[item] = nil, cap
                lowered = lowered + 1
                Settled(item, FinderUtils.FEW, nil)
            else
                Settled(item, "average", est[item] or nil)
            end
        end
        return { { over = cur.n, each = function(item, n)
            -- (A level of gear, under its place made negative, is priced by Levels.)
            if item > 0 then
                local goes = est[item] or nil
                local going, how = nil, nil
                local got, gw = cur.line.Read(item)
                if recount[item] then
                    -- Counted anew: its cheapest as kept, to LINE_MAX, with their weights.
                    if got then
                        going, how = FinderUtils.PriceOfKept(got, n, cur.b[item] or 0, goes, gw, cur.w[item], cur.wb[item], nil, Sold(item))
                    end
                elseif cur.want[item] then
                    -- The cheapest of its line as kept, the one at its quarter mark by weight among them (part G).
                    if got then
                        -- (With no average, old dear listings say nothing: FinderUtils.AloneWeight. Sales-first.)
                        local m, _q, _aside, wm = FinderUtils.LineOf(n, cur.b[item] or 0, goes, goes and cur.w[item] or FinderUtils.AloneWeight(got, gw, n), cur.wb[item])
                        local q = FinderUtils.QuarterOf(gw, 0, wm, #got)
                        going, how = FinderUtils.PriceOfLine(m, goes, got[1], got[2], got[3], got[math.min(q, #got)], q, nil, Sold(item))
                    end
                else
                    going, how = FinderUtils.PriceOfLine(n, goes, low1[item], low2[item], low3[item], nil, nil, nil, Sold(item))
                end
                if cur.cap[item] then
                    going, how = FinderUtils.UnderUnsold(going, how, cur.cap[item])     -- (its listings left unsold for days: a ceiling. gsl-writconf)
                end
                if how == "few" or (how == "listed" and going ~= goes) then
                    avg[item], est[item] = how == "listed" and goes or nil, going
                    lowered = lowered + 1
                else
                    how = "average"
                end
                Settled(item, how, goes)
            end
        end },
        -- Every other item read: its price, where it has one, is its average itself. (Of a
        -- putting right, the items it is for; of a building, all.)
        { over = touched or built.n, each = Rest },
        own, unsold, rest,
        -- One figure for the row and its deal: the Goes For column is what the Profit is of.
        { over = fresh, list = true, each = function(_, item)
            local row = built.deal[item]
            local goes = row and est[item]
            if goes then
                if goes ~= row.average then
                    row.average = goes
                    row.margin = DealsUtils.Margin(row.price, row.stack, goes, KEEP_SHARE)
                end
                row.fromListed = FinderUtils.MadeBy(avg[item], traders[item]) ~= "average"
            end
            if row and row.margin < DealsUtils.Floor(row.sales, rule) then
                built.deal[item] = nil
                built.why[item] = FinderUtils.WHY_CHEAPER     -- (named: Finder.ItemRow's `why`; gsl-miss)
                crowded = crowded + 1
            end
        end } }
    end

    -- How far the building is and how long its parts took, for whoever waits and for the log.
    -- (One table: the function below is at the 60 upvalues Lua allows a function.)
    local tell = {}
    do
        local spent, mark = { pool = GSL.PoolMb() }, startedMs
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
            -- And what the add-on pool did over the part (0.31.2; the user, 2026-12-06: "after
            -- a scan ... the memory usage is definitely going way, way up. Something is
            -- definitely not being released"). The names are asked about while the scans are
            -- read (GearVerdict, in Read), so the line names them in that part's clause: the
            -- first figure holds their cost, beside the reading's own; the middle one is the
            -- judging's alone. This departs from the diagnosis's string (its section 4, L5) on
            -- purpose: it had the names in the judging's clause, on the wrong premise that they
            -- are asked there (the review of the memory changes, F5).
            local pool = GSL.PoolMb()
            spent[part .. "Mb"], spent.pool = (pool and spent.pool) and pool - spent.pool or 0, pool or spent.pool
            if part == "count" then
                GSL.Log((update and "store: batch" or "finder: index") .. ": its time: the scans read in %d ms, %d would-be deal(s) judged in %d ms, %s%s; the add-on pool %+.2f MB while the scans were read and %d name(s) asked about, %+.2f MB while %d would-be deal(s) were judged, %+.2f MB while the scans were read once more",
                    spent.read or 0, judged, spent.judge or 0, tell.skipped and "the scans not read once more: nothing to count" or GSL.Fmt("the scans read once more for what the listings ask in %d ms", spent.count - (tell.rankMs or 0)),
                    (tell.ranked and GSL.Fmt("; and once more for the listing that leaves the most of %d item(s) (gear of several kinds, more than two listings under a price%s), in %d of %d scan(s), in %d ms", tell.ranked,
                        (tell.widened or 0) > 0 and GSL.Fmt("; %d for a deal mark by a price their listings made", tell.widened) or "", tell.rankScans or 0, #ids, tell.rankMs) or "")
                    .. (tell.reps and GSL.Fmt("; %d listing(s) that represent an item with no deal held judged in full for their gold", tell.reps) or ""),
                    spent.readMb or 0, (GSL.diagnostics.counters.gearNamesAsked or 0) - asked, spent.judgeMb or 0, judged, spent.countMb or 0)
            end
        end

        ---The would-be deals are judged, so what each item goes for by its averages is final:
        ---which items' cheapest three do not settle their price (`bandCheck`), and how many of
        ---the cheapest of their line are to be kept as the scans are read once more.
        function tell.Wants()
            -- (2026-12-06, part G: the line by weight. Each listing weighs one at the least, so its
            -- quarter mark lies no further up it than the ceil of a quarter of its weight (`reach`);
            -- with every weight one that is the count's quarter mark, as before. And where a weight
            -- is more than one, the place of the quarter mark among the cheapest three matters to an
            -- item of five or more with fewer than three at or under its average, or with none.)
            -- (A pass over the items, a slice a step: tell.Then. gsl-hitch.)
            local cur = built.cur
            return { over = cur.n, each = function(item, n)
                if not recount[item] then
                    local goes = est[item] or nil
                    local m, _q, aside, wm = FinderUtils.LineOf(n, cur.b[item] or 0, goes, cur.w[item], cur.wb[item])
                    local reach = math.min(m, math.ceil(wm * FinderUtils.QUARTER))
                    local placed = cur.w[item] ~= n and m >= FinderUtils.MIN_ALONE and not (goes and low3[item] and low3[item] <= goes)
                    if reach > FinderUtils.CROWD or aside or placed then
                        cur.want[item], cur.floor[item] = math.max(FinderUtils.CROWD, reach), aside and goes * MarketUtils.BARGAIN_SHARE or 0
                        bandCheck[item] = true
                    end
                end
            end }
        end

        ---The scans read once more: a listing of gear of several kinds of another level than its
        ---item's own is counted for that level's price, as an item's are (2026-12-06; Levels).
        ---@param item integer
        ---@param kind string the listing's kind
        ---@param each number
        ---@param expiry integer
        function tell.CountLevel(item, kind, each, expiry)
            local key = -(item * RANK_SPAN + RankOf(kind))
            Crowded(key, each, built.cur.at, expiry, built.cur.tr)
            Banded(key, each, expiry)
        end

        -- A building's end, for the listing that represents each item (0.32.0; FinderUtils, "the
        -- listing that represents an item"). What the items go for is settled by now, so the
        -- rivals found as the scans were read are set against it, and those that leave more
        -- than their item's cheapest are the index's (KeepRival).
        --
        -- Then the rank pass, for the items whose cheapest two do not settle it. Two kinds of
        -- item, and the scans are read once more only where this building read one:
        --   an item priced by a crowd above three bargains (Going marks it): every listing of
        --   it against what it goes for;
        --   gear of several kinds with a listing of more than its cheapest, or with a figure for
        --   another level than its cheapest listing's: each listing against its own level's
        --   figure. Of the level of its cheapest listing that is the item's own (est: judged,
        --   and its listings have had their say). Of another level it is that level's lowest
        --   average (rankEst), and that level's listings have their say here
        --   (FinderUtils.LevelBest), as an item's do.
        -- It comes last because it needs every figure final: a level's figure falls as later
        -- kinds are read, and an item's with its judging and its listings' say. A putting right
        -- empties the items it is for and reads them through the same passes, so it ends as a
        -- building does.
        local rank = nil
        ---An item whose deal mark the pick by the averages cannot make (2026-12-06, part C; the plan's S6):
        ---no gear of several kinds, priced by its listings (not "few"), lifted above its average or with
        ---none, a listing kept and no deal held of it.
        ---@param item integer
        ---@return boolean
        function tell.Widen(item)
            if kinds[item] or built.deal[item] or not est[item] or count[item] < 1 then
                return false
            end
            local how, average = FinderUtils.MadeBy(built.avg[item], traders[item])
            return how == "listed" and (average == nil or est[item] > average)
        end
        ---(gsl-hitch: as passes over the items, a slice a step, tell.Then; the last sets `tell.ranks`.)
        ---@return table[] passes; once run, `tell.ranks` is true where this building read items the rank pass is for
        function tell.Ranks()
            local set, found = {}, built.rivals
            built.rivals = nil
            local cur = built.cur
            local widened, widen, list, reps = 0, {}, {}, {}
            return { { over = found.rival, each = function(item)
                if kinds[item] then
                    set[item] = true
                else
                    FinderUtils.KeepRival(built, item, found, KEEP_SHARE)
                end
            end },
            -- An item of which a listing was passed over as the scans were read that neither
            -- its cheapest nor its rival is as good as (`more`: FinderUtils.Undercut, Rival),
            -- where more than its cheapest two may lie under its price: any of them may leave
            -- the most. (2026-12-06: a price at the quarter mark of a long line, one lifted
            -- above the average, or one with listings of an older scan under it has more than
            -- two under it; while the third cheapest of every listing was the price, only an
            -- item priced by a crowd above its bargains had.) No more than two lie under it
            -- where every listing of the item is current and its price is no more than the
            -- third cheapest of them.
            { over = found.more, each = function(item)
                if not kinds[item] and count[item] > 2 and est[item] and not (cur.n[item] == count[item] and est[item] <= low3[item]) then
                    set[item] = true
                end
            end },
            { over = built.rankEst, each = function(slot)
                local item = math.floor(slot / RANK_SPAN)
                if kinds[item] and (not touched or touched[item]) and count[item] > 0 and slot - item * RANK_SPAN ~= RankOf(text[item]) then
                    set[item] = true
                end
            end },
            -- The deal mark of an item its listings lifted above its average, or priced with no average
            -- by five or more (2026-12-06, part C; the plan's S6; the study's risk 1): the would-be deals
            -- were picked by the averages, so no listing of such an item was judged by its price. Its
            -- cheapest is, where it leaves a deal's worth by that price: read once more here and judged
            -- in Settle, MAX_JUDGED kept. Never an item priced by "few" (it marks nothing).
            -- (Set against that price: the listing that represents the item, its cheapest or its
            -- rival, whichever leaves more (FinderUtils.Represent), as its row shows it and as a
            -- trader's results and a scan's live deals judge every listing by the one price. The
            -- owner, 2026-12-06 about 21:00, on 0.33.0: "I backed out of it, and then the deal was
            -- missing ... I visited the trader. The bar is gold. It is a deal, so I did buy it, but
            -- for some reason, the table didn't show it." Through 0.33.0 the cheapest alone: a
            -- stack of 200 Ancestor Silk that left a deal's worth beside two of one that left 22
            -- was judged by nothing, so its row was white and out of the Deals tick while the
            -- trader's results framed it in gold.)
            { over = built.n, each = function(item)
                if (not touched or touched[item]) and not set[item] and tell.Widen(item) then
                    local _each, _stack, _trader, margin = FinderUtils.Represent(built, item, KEEP_SHARE)
                    if margin and margin >= floorKeep and margin >= DealsUtils.Floor(sales[item], rule) then
                        set[item], widen[item], widened = true, true, widened + 1
                    end
                end
            end },
            { over = set, each = function(item)
                list[#list + 1] = item
                FinderUtils.NoRival(built, item)
            end },
            -- And the items whose representative may be a deal with none held (found in review,
            -- 2026-12-06; JudgeRep below): of those the bound picked a would-be deal for, the
            -- ones whose cheapest or rival leaves the floor or more against what the item goes
            -- for now. (An item of the rank pass has no rival yet: by its cheapest, the one
            -- JudgeRep is for; a rival that pass finds is judged by Settle.)
            { over = best.price, each = function(item)
                if not kinds[item] and not built.deal[item] then
                    local _each, _stack, _trader, margin = FinderUtils.Represent(built, item, KEEP_SHARE)
                    if margin and margin >= floorKeep and margin >= DealsUtils.Floor(sales[item], rule) then
                        reps[#reps + 1] = item
                    end
                end
            end },
            { over = 1, each = function()
                tell.widened, tell.ranks = widened, false
                if #list == 0 and #reps == 0 then
                    return
                end
                table.sort(list)
                table.sort(reps)
                rank = { set = set, list = list, pick = #list > 0 and { trader = 1, at = 0, ids = {} } or nil, best = {}, levels = {}, at = 0, fromMs = GetGameTimeMilliseconds(), reps = reps, found = found, tried = {}, read = 0, widen = widen, due = {} }
                tell.ranks = true
            end } }
        end

        -- The passes over every item that end a phase (Going, tell.Wants, tell.Ranks), a slice at a time, the step's
        -- deadline read between slices (gsl-hitch). A pass is { over = a table (walked by `next`, or by place with
        -- `list`) or a count of items (1 to it), each = fun(key, value) }; the passes of one call run in order, each to
        -- its end before the next, so each reads what the ones before it made, as the loops they were did. `after` runs
        -- once the last is through, in the same step (it begins the next phase or the next passes).
        local PASS_SLICE = 64      -- items between two readings of the clock
        ---@param passes table[]
        ---@param after fun()
        function tell.Then(passes, after)
            tell.passes, tell.passAt, tell.key, tell.after = passes, 1, nil, after
            phase = "passes"
        end
        ---@param deadlineMs integer
        ---@return boolean through the last pass is through and `after` has run
        function tell.Run(deadlineMs)
            local passes = tell.passes
            local slice = 0
            while passes[tell.passAt] do
                local pass = passes[tell.passAt]
                local over, each, key, value = pass.over, pass.each, tell.key, nil
                while true do
                    if type(over) == "number" then
                        key = (key or 0) + 1
                        value = key <= over or nil
                    elseif pass.list then
                        key = (key or 0) + 1
                        value = over[key]
                    else
                        key, value = next(over, key)
                    end
                    if value == nil then
                        break
                    end
                    each(key, value)
                    slice = slice + 1
                    if slice >= PASS_SLICE then
                        slice = 0
                        if GetGameTimeMilliseconds() >= deadlineMs then
                            tell.key = key
                            return false
                        end
                    end
                end
                tell.passAt, tell.key = tell.passAt + 1, nil
            end
            local after = tell.after
            tell.passes, tell.after = {}, nil
            after()
            return true
        end
        ---Every item's price settled (Going), then the rank pass's items picked (tell.Ranks): then the rank pass, or the end.
        ---@param first table[]|nil passes to run before Going's
        function tell.ToTheEnd(first)
            local passes = first or {}
            for _, pass in ipairs(Going()) do
                passes[#passes + 1] = pass
            end
            tell.Then(passes, function()
                -- (Every line is priced: what was kept of them is let go now, not at the building's end. gsl-lean)
                built.cur.line = nil
                tell.Then(tell.Ranks(), function()
                    phase = tell.ranks and "rank" or "done"
                    -- (The would-be deals are judged and the rank pass's items picked: theirs are let go. gsl-lean)
                    best.price = nil
                end)
            end)
        end
        ---The scans are read: the would-be deals picked (a pass over the items), sorted the best first, then judged.
        function tell.Candidates()
            -- (The scans are read: of what went between them only each key's number and its sales are asked from here,
            -- and the trader each item was last seen at not at all. Let go now, not at the building's end. gsl-lean)
            gk.count, gk.pace, gk.head, gk.after, gk.price, built.cur.goneP = nil, nil, nil, nil, nil, nil
            lastTrader, folded = nil, nil
            candidates = {}
            tell.Then({ { over = best.price, each = function(item, price)
                if kinds[item] then
                    -- Gear's cheapest listing against what the gear goes for, every kind read.
                    -- (The cheapest and no other: what the gear goes for is that listing's level's.)
                    local stack = best.stack[item]
                    local margin = est[item] and price / stack <= (built.lo[item] or 0) and DealsUtils.Margin(price, stack, est[item], KEEP_SHARE) or nil
                    best.margin[item] = (margin and margin >= floorKeep and margin >= DealsUtils.Floor(sales[item], rule)) and margin or nil
                end
                if best.margin[item] then
                    candidates[#candidates + 1] = item
                end
            end } }, function()
                -- (Sorted a slice at a time as well: some thousands of them took 15 ms on the Mac in one step.)
                local margins = best.margin
                local pass, sorted = tell.SortPass(candidates, function(a, b)
                    if margins[a] ~= margins[b] then
                        return margins[a] > margins[b]
                    end
                    return a < b
                end)
                tell.Then({ pass }, function()
                    candidates = sorted()
                    phase = "judge"
                    tell.Ended("read")
                end)
            end)
        end
        ---A list sorted by `less` as a pass (tell.Then): a merge sort from runs of one up, each element's move one step
        ---of the pass. `less` is a strict order (ties broken by the item), so the order is the one table.sort gives.
        ---@param list table
        ---@param less fun(a: any, b: any): boolean
        ---@return table pass
        ---@return fun(): table sorted the sorted list, once the pass is through
        function tell.SortPass(list, less)
            local n, levels, width = #list, 0, 1
            while width < n do
                width, levels = width * 2, levels + 1
            end
            local src, dst, lo, i, j, k, mid, hi = list, {}, 1, nil, nil, nil, nil, nil
            width = 1
            return { over = n * levels, each = function()
                if not i then
                    mid, hi = math.min(lo + width, n + 1), math.min(lo + 2 * width, n + 1)
                    i, j, k = lo, mid, lo
                end
                if i < mid and (j >= hi or not less(src[j], src[i])) then
                    dst[k], i = src[i], i + 1
                else
                    dst[k], j = src[j], j + 1
                end
                k = k + 1
                if k >= hi then
                    lo, i = hi, nil
                    if lo > n then
                        src, dst, width, lo = dst, src, width * 2, 1
                    end
                end
            end }, function()
                return src
            end
        end
        ---The would-be deals are judged and what each item's line wants is known (tell.Wants): the scans once more
        ---where there is something to count, else every item's price settled.
        function tell.Counted()
            -- (The would-be deals are judged: of their listings only which items had one is asked from here, by
            -- tell.Ranks, and the list of them not at all. Let go now. gsl-lean)
            best.place, best.stack, best.expiry, best.seller, best.trader, best.margin, candidates = nil, nil, nil, nil, nil, nil, nil
            if deals == 0 and next(recount) == nil and next(bandCheck) == nil then
                tell.skipped = true
                tell.ToTheEnd()
                return
            end
            -- The scans once more, for two things. The deals against the other listings of their
            -- items, counted over every scan as Finder.Deals does: only the deals found now, one
            -- held from before has been set against the others already. And the items to count
            -- anew for what their listings say they go for. By item: gear's every kind is a
            -- listing of it (byText has each kind's text).
            for j, item in ipairs(fresh) do
                listedOf.at[item] = j
                listedOf.Begin(j, built.deal[item].average)
            end
            for item in pairs(recount) do
                Crowded(item, nil)
            end
            countCursor, current = QueryUtils.NewCursor(ids, now), nil
            countCursor.only = only
            phase = "count"
        end
        ---A deal found now, against the other listings of its item counted over every scan (a pass over `fresh`).
        function tell.AgainstOthers(_, item)
            FinderUtils.SetAgainstOthers(built.deal[item], listedOf.Read(listedOf.at[item]), KEEP_SHARE)
        end

        ---The listing that represents an item, where no deal is held of the item and it leaves
        ---the deal floor or more against what the item goes for: judged in full, as a would-be
        ---deal is, so that the row is gold where the deal rule calls its listing a deal (found
        ---in review, 2026-12-06). The index judges one listing an item, the bound's pick, and
        ---where the item's listings then say it goes for less (Going) that pick is often no
        ---deal while a cheaper, smaller listing is: the row read "+10,400" in white and the
        ---Deals tick hid it. One judging an item at most, counted with the others against
        ---MAX_JUDGED and JUDGED_PER_FRAME; on a putting right as on a building, since the items
        ---put right are read through the same passes. Not judged: gear of several kinds (its
        ---cheapest is the would-be deal, and its rival is judged by Settle), and a listing
        ---whose place in its scan was not kept (no deal by the bound, which is no lower than
        ---what the item goes for).
        ---@param item integer
        local function JudgeRep(item)
            if built.deal[item] or rank.tried[item] then
                return
            end
            local sale, goes = FinderUtils.RepSale(built, item, rank.found, KEEP_SHARE)
            if not sale or sale[7] < floorKeep or sale[7] < DealsUtils.Floor(sales[item], rule) then
                return
            end
            -- (Queued with the pass's other judgings: JudgeDue. gsl-miss.)
            rank.due[#rank.due + 1] = { item, sale, goes, nil, true }
        end

        ---The late pass's judgings (Settle's and JudgeRep's), once every item's listings are read:
        ---the best first (FinderUtils.SortDue), MAX_JUDGED of this pass's own; the rest marked
        ---unjudged and counted (gsl-miss, 2026-12-06; FinderUtils, "the bound on judgings").
        ---Through 0.33.6 each was judged as it was met, while the would-be deals' pass had left
        ---some of one count of MAX_JUDGED: where that pass spent it all, none was.
        ---@return boolean done
        local function JudgeDue()
            local due = rank.due
            if not rank.dueAt then
                FinderUtils.SortDue(due)
                rank.dueAt = 0
            end
            if rank.dueAt >= #due then
                return true
            end
            -- (Of the judgings made: one that waits for a view is none, as in the would-be deals' pass. The
            -- merge of 0.33.7 into the lean-memory work; through 0.33.7 each one queued was a judging.)
            if (rank.dueJudged or 0) >= MAX_JUDGED then
                FinderUtils.LeftUnjudged(built, due, rank.dueAt + 1)
                return true
            end
            rank.dueAt = rank.dueAt + 1
            local item, sale, goes, slot, rep = due[rank.dueAt][1], due[rank.dueAt][2], due[rank.dueAt][3], due[rank.dueAt][4], due[rank.dueAt][5]
            built.why[item] = nil
            local was = judged
            -- (A judging that would ask the game waits for a view, as the would-be deals' do (P2, at JUDGE):
            -- so at the building this pass judges only the items whose answers are saved, and what it
            -- leaves past its bound, marked unjudged, is judged where a view shows its row as a waiting
            -- one is (Finder.Trade; FinderUtils.Unjudged). The merge of 0.33.7 into the lean-memory work.)
            local waits = JudgeRival(item, sale, goes, slot) == false
            rank.dueJudged = (rank.dueJudged or 0) + judged - was
            tell.late = (tell.late or 0) + judged - was     -- (judgings of the building's end: the log's count of would-be deals spared leaves them out)
            rank.judgedNow = rank.judgedNow + 1
            if rep and not waits then
                tell.reps = (tell.reps or 0) + 1
                GSL.Count("indexRepsJudged")
                local row = built.deal[item]
                if row then
                    -- (As Going says of a deal the bound picked: the figure is the listings'. By FinderUtils.MadeBy's
                    -- word from 2026-12-06, review R1 of 0.33.0, finding 6; until then `built.avg[item] ~= nil`.)
                    row.fromListed = FinderUtils.MadeBy(built.avg[item], built.traders[item]) ~= "average"
                end
            end
            return false
        end

        ---An item's listings are read: its rival is the one that leaves the most, where that is more than its cheapest does.
        local function Settle(item)
            local sale, goes, slotOf = rank.best[item], est[item] or nil, nil
            -- (An item with no other level has no list of them: none is made for the asking. Found in review, 2026-12-06.)
            local others = rank.levels[item]
            if others then
                for slot, level in pairs(others) do
                    -- (Each listing against its level's price, by the one rule: Levels. 2026-12-06.)
                    local other, levelGoes = FinderUtils.LevelBest(level, built.rankEst[slot])
                    if other then
                        local better = not sale or other[7] > sale[7]
                        if not better and other[7] == sale[7] then
                            -- A tie: the cheaper for one; then the item's own level; then the lower level.
                            local each, was = other[3] / other[2], sale[3] / sale[2]
                            better = each < was or (each == was and slotOf ~= nil and slot < slotOf)
                        end
                        if better then
                            sale, goes, slotOf = other, levelGoes, slot
                        end
                    end
                end
            end
            if not sale then
                return
            end
            local stack = built.loStack[item]
            local cheapest = est[item] and stack and DealsUtils.Margin(math.floor(lo[item] * stack + 0.5), stack, est[item], KEEP_SHARE) or nil
            -- (2026-12-06, part C: an item read here for its deal mark alone, tell.Widen, has its cheapest
            -- judged where that one leaves the most.)
            local widen = not slotOf and tell.Widen(item)
            if cheapest and sale[7] <= cheapest and not widen then
                return      -- its cheapest leaves as much: that one represents it
            end
            if not (cheapest and sale[7] <= cheapest) then
                built.rival[item], built.rivalStack[item], built.rivalAt[item] = sale[3], sale[2], sale[6]
                built.rivalEnds[item] = sale[4]
                built.rivalKind[item], built.rivalGoes[item] = kinds[item] and sale[8] or nil, slotOf and goes or nil
            end
            -- (Judged in full only where it is a would-be deal by the bound as well, as the
            -- would-be deals are picked: what the item goes for may now lie above its averages,
            -- or it may have none, and a judging is a question to the game. 2026-12-06.)
            -- (Nor where its level's price was made by "few": it marks nothing. 2026-12-06.)
            -- (Queued, and judged once every item's listings are read, the best first: JudgeDue. gsl-miss.)
            if not built.deal[item] and sale[7] >= floorKeep and sale[7] >= DealsUtils.Floor(sales[item], rule)
                and (slotOf or widen or (upper[item] and DealsUtils.Margin(sale[3], sale[2], upper[item], KEEP_SHARE) >= floorKeep))
                and not (slotOf and FinderUtils.MadeBy(nil, built.rankBasis[slotOf]) == "few") then
                rank.due[#rank.due + 1] = { item, sale, goes, slotOf }
                rank.tried[item] = true     -- its representative is to have its judging (or waits for a view, P2): JudgeRep leaves it
            end
        end

        ---@param deadlineMs integer
        ---@return boolean done
        function tell.Rank(deadlineMs)
            if rank.pick then
                -- Only the scans that list an item of the set are read (found in review,
                -- 2026-12-06: the pass read every scan kept once more, in a building and after
                -- most scans with the Market up, where one item of a store's is enough to set it
                -- off). First each scan's own list of items is walked, its items and not its
                -- listings, up to the first that is of the set: so many a frame.
                local pick, set, left = rank.pick, rank.set, RANK_ITEMS_PER_FRAME
                while left > 0 do
                    local traderId = ids[pick.trader]
                    if not traderId then
                        rank.cursor, tell.rankScans, rank.pick = QueryUtils.NewCursor(pick.ids, now), #pick.ids, nil
                        rank.cursor.only = only
                        break
                    end
                    local record = Scan.Record(traderId)
                    -- (A scan in the packed form has no list of its own: its listings are walked, each naming a place of the one item list.)
                    local packed = record and record.v == 2
                    local items = record and Scan.ItemsOf(record)
                    local count, listed = packed and record.n or (items and #items or 0), false
                    while pick.at < count and left > 0 do
                        pick.at, left = pick.at + 1, left - 1
                        local at = pick.at
                        if packed then
                            local block = record.blocks[math.floor((at - 1) / 120) + 1]
                            if only and block and (at - 1) % 120 == 0 and not only(block) then
                                -- (a block holding none of the round's places: passed over whole, `update.only` above)
                                pick.at = math.min(count, pick.at + 119)
                                block = nil
                            end
                            at = block and StoreUtils.ReadDigits(block, (at - 1) % 120 * 15 + 1, 3) or 0
                        end
                        local item = byText[items[at] or ""]
                        if item and set[item] then
                            listed = true
                            break
                        end
                    end
                    if listed then
                        pick.ids[#pick.ids + 1] = traderId
                    end
                    if listed or pick.at >= count then
                        pick.trader, pick.at = pick.trader + 1, 0
                    end
                    if GetGameTimeMilliseconds() >= deadlineMs then
                        break
                    end
                end
                if rank.pick then
                    return false    -- more scans' lists to walk; else on to the reading in the same frame
                end
            end
            if rank.cursor then
                local set, best, levels = rank.set, rank.best, rank.levels
                for _ = 1, BLOCKS_PER_FRAME do
                    local traderId, block = QueryUtils.NextBlock(rank.cursor, Scan.Record)
                    if not traderId then
                        rank.cursor = nil
                        GSL.Count("indexRankBlocks", rank.read)
                        break
                    end
                    rank.read = rank.read + 1
                    if traderId ~= rank.current then
                        local record = Scan.Record(traderId)
                        rank.current, rank.items, rank.skip = traderId, Scan.ItemsOf(record), Scan.SellerPlace(record, me)
                        for position in pairs(itemOfShared) do
                            itemOfShared[position] = nil
                        end
                    end
                    -- (One function a building, not one a block: Read's note. It reads the scan in hand off `rank`. p4-garbage)
                    local rankSale = built.cur.rankSale
                    if not rankSale then
                      rankSale = function(position, stack, price, time, seller)
                        local items, skip, traderId, set, best, levels = rank.items, rank.skip, rank.current, rank.set, rank.best, rank.levels
                        if time < now or stack <= 0 or price <= 0 or (skip > 0 and seller == skip) then
                            return
                        end
                        local item = itemOfShared[position]
                        if item == nil then
                            item = byText[items[position] or ""] or false
                            if item and not set[item] then
                                item = false
                            end
                            itemOfShared[position] = item
                        end
                        if not item then
                            return
                        end
                        local kind, each = items[position], price / stack
                        if each == lo[item] and stack == built.loStack[item] and traderId == built.loAt[item] and (not kinds[item] or kind == text[item]) and not rank.widen[item] then
                            return      -- its cheapest listing: the one the rival is set against (read for a deal mark alone, it is taken: tell.Ranks)
                        end
                        if kinds[item] then
                            local level = RankOf(kind)
                            if level ~= RankOf(text[item]) then
                                -- Of another level than the item's own figure is of: against that level's price.
                                local slot = item * RANK_SPAN + level
                                local average = built.rankEst[slot]     -- (its price by the rule: Levels)
                                if average then
                                    local ofItem = levels[item]
                                    if not ofItem then
                                        ofItem = {}
                                        levels[item] = ofItem
                                    end
                                    local kept = ofItem[slot]
                                    if not kept then
                                        kept = FinderUtils.NewLevel()
                                        ofItem[slot] = kept
                                    end
                                    FinderUtils.LevelTake(kept, average, KEEP_SHARE, position, stack, price, time, seller, traderId, kind)
                                end
                                return
                            end
                        end
                        local goes = est[item]
                        if not goes then
                            return
                        end
                        local margin = DealsUtils.Margin(price, stack, goes, KEEP_SHARE)
                        local kept = best[item]
                        if margin > 0 and (not kept or margin > kept[7] or (margin == kept[7] and each < kept[3] / kept[2])) then
                            if not kept then
                                kept = {}
                                best[item] = kept
                            end
                            kept[1], kept[2], kept[3], kept[4], kept[5], kept[6], kept[7], kept[8] = position, stack, price, time, seller, traderId, margin, kind
                        end
                      end
                      built.cur.rankSale = rankSale
                    end
                    StoreUtils.EachSale(block, rankSale, rank.cursor.t0)
                    if GetGameTimeMilliseconds() >= deadlineMs then
                        break
                    end
                end
                return false
            end
            -- (An item's settling is sums; a judging is questions to the game: so many of those a frame, as of the would-be deals.)
            rank.judgedNow = 0
            while rank.judgedNow < JUDGED_PER_FRAME do
                rank.at = rank.at + 1
                local item = rank.list[rank.at]
                if item then
                    Settle(item)
                else
                    -- (Then the representatives that may be deals with none held: JudgeRep; then
                    -- the judgings both queued, the best first: JudgeDue.)
                    item = rank.reps[rank.at - #rank.list]
                    if item then
                        JudgeRep(item)
                    elseif JudgeDue() then
                        tell.ranked, tell.rankMs = #rank.list > 0 and #rank.list or nil, GetGameTimeMilliseconds() - rank.fromMs
                        rank = nil
                        return true
                    end
                end
                if GetGameTimeMilliseconds() >= deadlineMs then
                    break
                end
            end
            return false
        end
    end

    tell.Gone = goneWalk.Run
    return function(deadlineMs)
        if not emptyDone then
            if not EmptyTouched(deadlineMs) then
                return false
            end
        end
        if not keysDone then
            if not MakeOnlyKeys(deadlineMs) then
                return false
            end
        end
        if phase == "gone" then
            if tell.Gone(deadlineMs) then
                phase = "read"
            end
            return false
        elseif phase == "passes" then
            tell.Run(deadlineMs)      -- (the passes that end a phase, a slice a step: tell.Then; the last begins the next phase)
            return false
        elseif phase == "read" then
            if Read(deadlineMs) then
                tell.Candidates()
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
            FinderUtils.LeftUnjudged(built, candidates, at + 1)     -- (marked: the late pass may judge some of them yet. gsl-miss)
            tell.Then({ tell.Wants() }, tell.Counted)
            return false
        elseif phase == "count" then
            for _ = 1, BLOCKS_PER_FRAME do
                -- (a block begun in the step before: the rest of it, the scan in hand unchanged)
                local traderId, block = current, countCursor.rest
                if not block then
                    traderId, block = QueryUtils.NextBlock(countCursor, Scan.Record)
                end
                if not traderId then
                    -- (How many others there are, for the words beside a deal; Going has the last word on what it leaves.)
                    tell.ToTheEnd({ { over = fresh, list = true, each = tell.AgainstOthers } })
                    return false
                end
                if traderId ~= current then
                    current, countItems = traderId, Scan.ItemsOf(Scan.Record(traderId))
                    built.cur.at, built.cur.tr = Scan.Record(traderId).at or 0, built.cur.traffic[traderId]
                    for position in pairs(itemOfShared) do
                        itemOfShared[position] = nil
                    end
                    listedSkip = Scan.SellerPlace(Scan.Record(traderId), me)
                end
                -- (One function a building, not one a block: Read's note. p4-garbage)
                local countSale = built.cur.countSale
                if not countSale then
                  countSale = function(position, stack, price, time, seller)
                    if time < now or stack <= 0 or price <= 0 or (listedSkip > 0 and seller == listedSkip) then
                        return
                    end
                    local item = itemOfShared[position]
                    if item == nil then
                        item = byText[countItems[position] or ""] or false
                        if item and not (listedOf.at[item] or recount[item] or bandCheck[item]) then
                            item = false
                        end
                        itemOfShared[position] = item
                    end
                    if not item then
                        return
                    end
                    local each = price / stack
                    local j = listedOf.at[item]
                    if j then
                        FinderUtils.CountListed(listedOf.Read(j), each)
                        listedOf.Write(j)
                    end
                    if OfItsLevel(item, countItems[position]) then
                        if recount[item] then
                            Crowded(item, each, built.cur.at, time, built.cur.tr)
                        end
                        if recount[item] or bandCheck[item] then
                            Banded(item, each, time)
                        end
                    elseif recount[item] then
                        tell.CountLevel(item, countItems[position], each, time)     -- another level of gear (2026-12-06)
                    end
                  end
                  built.cur.countSale = countSale
                end
                if update and countCursor.t0 then
                    -- A putting right (a store round's batch) looks at its deadline every 12 listings, as Read does: a
                    -- block of 120 counted whole was a step of 14 to 16 console ms in a round of 6,000 groups on the bench
                    -- (review-1 R6). The rest of the block is counted next step.
                    local at, last = countCursor.restAt or 1, #block - 14
                    while at <= last do
                        local to = math.min(last, at + 11 * 15)
                        StoreUtils.EachPackedRange(block, countSale, countCursor.t0, at, to)
                        at = to + 15
                        if at <= last and GetGameTimeMilliseconds() >= deadlineMs then
                            countCursor.rest, countCursor.restAt = block, at
                            tell.CountFar()
                            return false
                        end
                    end
                    countCursor.rest, countCursor.restAt = nil, nil
                else
                    StoreUtils.EachSale(block, countSale, countCursor.t0)
                end
                if GetGameTimeMilliseconds() >= deadlineMs then
                    break
                end
            end
            tell.CountFar()
            return false
        elseif phase == "rank" then
            if tell.Rank(deadlineMs) then
                phase = "done"
            end
            return false
        end
        tell.Far("count", 1)
        tell.Ended("count")
        built.cur = nil
        -- How many would-be deals the bound left unjudged, of the whole index: the Market says it (gsl-miss).
        built.unjudged = FinderUtils.CountUnjudged(built.why)
        if update then
            -- The figures of the whole, counted from the items: the items put right had theirs emptied.
            local all, dealsHeld = 0, 0
            -- (A store round's scratch holds a batch's groups of all of them: its whole's figures are nobody's, and the
            -- walk of every item of it, through the scratch's zero-count stand-in, was a step of 40 console ms a batch:
            -- console-0540.md F1.)
            for item = 1, update.noTotals and 0 or built.n do
                all = all + count[item]
            end
            for _ in pairs(built.deal) do
                dealsHeld = dealsHeld + 1
            end
            built.listings, built.deals, built.scans, built.adjusted, built.left, built.met = all, dealsHeld, #ids, nil, nil, nil
            GSL.Count("indexUpdated")
            GSL.Log("store: batch worked: %d of %d item(s) of its scratch, the marked groups' items, read from %d scan(s): %d listing(s) of theirs; %d deal(s) among them (%d would-be judged, %d spared by what is known, %d not reached, %d no deal against %d or more cheaper listings), %d deal(s) in all; %d of them go for what their current listings ask, not their average; %d ms; %s; %d judging(s) wait for a view",
                touchedCount, built.n, #ids, listings, deals - crowded, judged, at - judged + (tell.late or 0), built.unjudged, crowded, FinderUtils.CROWD, built.deals, lowered, GetGameTimeMilliseconds() - startedMs, GSL.MemText(), waiting)
            return true
        end
        built.listings, built.deals = listings, deals - crowded
        index = built
        GSL.Count("indexBuilt")
        GSL.Log("finder: index: %d item(s) of %d listing(s) in %d scan(s); %d deal(s) (%d would-be judged, %d spared by what is known, %d not reached, %d no deal against %d or more cheaper listings); averages for %d item(s) from TSC's table, %d from the guilds; %d item(s) with listings gone between scans; %d item(s) go for what their current listings ask, not their average; %d ms; %s; %d judging(s) wait for a view: the game is asked about an item where a view shows its row",
            built.n, listings, #ids, built.deals, judged, at - judged + (tell.late or 0), built.unjudged, crowded, FinderUtils.CROWD, found.tsc, found.guild,
            (function() local n = 0 for _ in pairs(built.gone) do n = n + 1 end return n end)(), lowered, GetGameTimeMilliseconds() - startedMs, GSL.MemText(), waiting)
        do
            local names, together = 0, 0
            for _, count in pairs(kinds) do
                names, together = names + 1, together + count
            end
            local unjudged = 0
            for _ in pairs(unbound) do
                unjudged = unjudged + 1
            end
            GSL.Log("finder: index: gear: %d name(s) hold %d kind(s) of theirs as one item each; the game was asked about %d name(s) for it, and about %d piece(s) whether a companion's (%d not, for want of room); %d item(s) with no average had their cheapest listing kept for a kind met later; %s",
                names, together, (GSL.diagnostics.counters.gearNamesAsked or 0) - asked, found.asked or 0, found.notAsked or 0, unjudged, GSL.MemText())
        end
        return true
    end
end

---The deal the index holds of an item, for whatever shows or tells deals: the Market's rows,
---its Deals tick, a scan's alert. None of an item whose price was made by "few" (one to four
---current listings and no average), whatever picked one for it: such a price is shown, and
---never makes a deal mark or a scan's alert (2026-12-06).
---@param held table the index
---@param item integer
---@return table|nil deal
local function DealOf(held, item)
    local deal = held.deal[item]
    if deal and FinderUtils.MadeBy(nil, held.traders[item]) == "few" then
        return nil
    end
    return deal
end

---What the index holds of one store's deals, told as a scan's end tells them (TellScanDeals reads
---the store's scan for them where no index is held).
---@param held table the index
---@param data table Scan.Listen's "scanned": { guildId, name, kept, done }
local function TellIndexDeals(held, data)
    if not GSL.Fixed.scanMarket or not (data.kept and data.done) then     -- (the lean pass, 2026-12-07: Market during a scan is fixed, GSL.Fixed; through 0.37.4 the saved key)
        return
    end
    local rule, now, rows = Deals.Rule(), GetTimeStamp(), {}
    for item in pairs(held.deal) do
        local row = DealOf(held, item)
        if row and row.trader == data.guildId and DealsUtils.Sells(DealsUtils.Tier(held.pace[item], now), rule) then
            rows[#rows + 1] = row
        end
    end
    local text = FinderUtils.ScanDealsText(data.name, rows)
    GSL.Log("scan deals at %s (%d), off the index: %s", tostring(data.name), data.guildId, text or "none")
    scanDeals = { text = text or (tostring(data.name) .. ": no deals."), at = now }
end



---The listing that represents an item of the index on its row of the Market, the one that
---leaves the most (FinderUtils.Represent), and whether the deal rule calls it a deal.
---
---The index holds one deal an item: the listing its bound picked, judged in full (IndexBuilder).
---Where that is the representative, the row's gold is that deal. Where it is another listing of
---the item, the representative leaves at least as much against the same figure, so it is a deal
---by the same rule and gold with its own margin: a row never shows the figures of two listings.
---(They are two listings where the bound, which is no lower than what the item goes for, picked
---a large stack that the lower figure makes the lesser; and for gear, whose deal is judged on
---its cheapest listing.) An item with no deal held has no gold, whatever its representative
---leaves: nothing of it was judged a deal. (From the review of 0.32.0, 2026-12-06, the listing
---that represents such an item is judged in full at a building's end where it leaves the floor
---or more, and is then its deal: IndexBuilder's JudgeRep.)
---@param held table the index
---@param item integer
---@return number|nil each, integer|nil stack, integer|nil trader, integer|nil margin, integer|nil price, number|nil goes, string kind FinderUtils.Represent's
---@return boolean gold the deal rule calls the representative a deal
---@return table|nil deal the index's deal of the item, where it is this listing
---@return integer|nil expiry when this listing runs out (FinderUtils.Represent's), nil where not known
local function RepOf(held, item)
    local each, stack, trader, margin, price, goes, kind, expiry = FinderUtils.Represent(held, item, KEEP_SHARE)
    local deal = DealOf(held, item)
    local same = deal ~= nil and deal.trader == trader and deal.stack == stack and deal.price == price
    return each, stack, trader, margin, price, goes, kind, deal ~= nil and margin ~= nil and (same or margin >= deal.margin), same and deal or nil, expiry
end

---What an item is worth in an order of the one table; nil where it has no such figure (it comes last).
---When an item of the index was last seen for sale: its deal's listing where it has one (the scan
---of that trader: a deal is only as good as it is fresh, and the ones worth having go within
---hours), else the newest scan that holds a listing of it.
---@param held table the index
---@param item integer
---@return integer|nil seconds since 1970
local function SeenOf(held, item)
    -- From 0.32.0 the listing Seen goes by is the one that represents the row, the most
    -- profitable (RepOf; the user, 2026-12-06: "all the rest of the data should also be correct,
    -- like the trader and the location for the most profitable one rather than the lowest
    -- price"). His words of the same day below, that it is the lowest-priced one's, are
    -- superseded by that; what they say of a listing that is gone carries over: the next most
    -- profitable takes its place, "whatever its last seen time is".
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
    local each, _stack, trader, _margin, _price, _goes, kind = FinderUtils.Represent(held, item, KEEP_SHARE)
    local record = trader and Scan.Record(trader) or nil
    local foundAt = record and record.foundAt
    if foundAt and record.foundLo then
        local key = string.match(kind, "^[^;]*")
        local at, lowest = foundAt[key], record.foundLo[key]
        -- (At that price and no other: a sighting cheaper than the lowest is of a listing that
        -- is gone, bought or run out, and the next cheapest was not seen then. Found in review.)
        if at and lowest and at > record.at and lowest == each then
            return at
        end
    end
    return record and record.at or (held.seen and held.seen[item]) or nil
end

-- What buying the listing that represents an item and selling it on at what it goes for would
-- leave: the fee and the trader's cut off what it goes for, less its price, for the whole of
-- its stack (RepOf). Every item with both figures has it, a loss as well as a profit (the user,
-- 2026-12-05: "there should always be a number there ... it's fine for there to be negative
-- numbers ... that's how much cheaper it is than it should be"). Through 0.31.0 this was a
-- deal's listing's where the item had one, and else what one bought at the lowest price would
-- leave (ResaleOf): the figures of two listings in one row, which is what the user saw on
-- 2026-12-06 ("a lowest-priced item, but it only had a multiplier of 2 items, even though the
-- profit number was huge").
-- The orders of the Market by its columns go by that listing: its price for one, what it
-- leaves, that against its price, when it was seen. (`lo` is the name the price column's order
-- has had since the column showed the lowest price: a saved order keeps working.)
local TRADE_VALUE = {
    count = function(held, item) return held.count[item] end,
    -- How many the representative listing is of: the N column (2026-12-06, part E).
    stack = function(held, item) local _each, stack = RepOf(held, item) return stack end,
    lo = function(held, item) return (RepOf(held, item)) end,
    est = function(held, item) local _each, _stack, _trader, _margin, _price, goes = RepOf(held, item) return goes end,
    margin = function(held, item) local _each, _stack, _trader, margin = RepOf(held, item) return margin end,
    ["return"] = function(held, item) local _each, _stack, _trader, margin, price = RepOf(held, item) return margin and DealsUtils.Return(margin, price) end,
    -- How fast it sells, then the return of its deal: the order deals are worth having in.
    sales = function(held, item)
        local _each, _stack, _trader, margin, price, _goes, _kind, gold = RepOf(held, item)
        -- An item whose judging waits for a view (P2) ranks as the would-be deal it is by the averages: so
        -- the rows this order picks are the ones a building that judged every would-be deal picked, and
        -- they are the rows asked about. Ranked as a plain row it fell below the rows shown, where no view
        -- ever asked about it (the review of the lean-memory work, R3).
        -- (And one the bound left unjudged, judged as a waiting one is: the merge of 0.33.7.)
        gold = gold or (margin ~= nil and held.wait ~= nil and FinderUtils.Unjudged(held, item))
        return DealsUtils.Rank(DealsUtils.Tier(held.pace and held.pace[item], GetTimeStamp()), gold and margin or nil, gold and price or nil)
    end,
    oldest = function(held, item) return held.soonest[item] end,
    -- The confidence figure (2026-12-06; FinderUtils.Confidence): asked as `sort = "conf"`,
    -- highest first with `down`; an item with no price has none and comes last.
    conf = function(held, item)
        local _each, _stack, _trader, _margin, _price, _goes, kind = RepOf(held, item)
        local _price2, _how, figure = PriceAt(held, item, kind)
        return figure
    end,
    total = function(held, item) return held.total[item] end,     -- no column's now; an order all the same
    -- How long the representative has been up for sale (the Market's Age, after 0.33.3): asked as
    -- `sort = "age"`, the oldest first with `down`; an item whose listing's end is not known comes last.
    age = function(held, item)
        local _each, _stack, _trader, _margin, _price, _goes, _kind, _gold, _deal, expiry = RepOf(held, item)
        return expiry and math.max(0, GetTimeStamp() - FinderUtils.ListedAt(expiry)) or nil
    end,
    seen = SeenOf,
}

---What a reading of the Market asks of an item, by its ticks and its words: made once a reading,
---for the items of the index (Finder.Trade) and for the deals a scan under way has passed
---(Finder.LiveRows). Each kind ticked must hold (a kind is ticked or not from 0.32.0; the user,
---2026-12-06: "The first filter for deals, fast sellers, and scalp candidates can just be regular
---checkboxes. They don't need to invert." Through 0.31.0 none ticked out might hold either; a tick
---out a reading is still handed cuts nothing). The categories keep their three states.
---@param spec table Finder.Trade's
---@param rule table Deals.Rule's
---@return table { wanted: table<string, true>, anyKind, minTier, prices, categories, notCategories, patterns }
local function TradeAsk(spec, rule)
    local wanted = {}
    local kindsIn = FinderUtils.SplitTicks(spec.kinds)
    for _, kind in ipairs(kindsIn) do
        wanted[kind] = true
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
    -- Everything the row shows of a listing is the one listing's that represents it (RepOf;
    -- 0.32.0): its price for one and its stack (rep, repStack), its trader (repAt), what it
    -- leaves and that against its price (profit, percent), when it was seen, the gold of its
    -- deal, and for gear its kind, with what that kind's level goes for (est). The item's
    -- lowest price stays beside them as the index has it (lo, loStack, loAt).
    local each, stack, trader, margin, price, goes, kind, gold, deal = RepOf(held, item)
    local key, quality, name = StoreUtils.ReadItem(kind)
    -- The count of traders, the confidence figure and how the price was made are one number
    -- (FinderUtils.Basis; 2026-12-06): `conf` the figure (nil where there is no price), `madeBy`
    -- "listed", "average" or "few" (nil where there is no price).
    -- (For gear of several kinds, those of the representative's level: PriceAt.)
    local traders = FinderUtils.Basis(held.traders[item])
    local _goes, how, conf = PriceAt(held, item, kind)
    local sold = held.sales[item]
    -- What may be gear and is under the highest level says its level after its name;
    -- gear of several kinds goes by its name and level (FinderUtils.GearKey).
    local gearKey = GearKeyOf(kind)
    local level = gearKey and FinderUtils.RankLabel(RankOf(kind)) or ""
    if level ~= "" then
        name = GSL.Fmt("%s (%s)", name, level)
    end
    if gold and not deal then
        -- (Another listing than the one the index judged, and a deal by the same rule: RepOf.)
        deal = { margin = margin, price = price, stack = stack, trader = trader }
    elseif deal and held.isStore then
        -- (The store's view hands every reader one deal table, decoded again for the next group read (MarketStore.View):
        -- a row keeps its own copy. Found in step 7: every row's gold was the last row read's.)
        local own = {}
        for k, v in pairs(deal) do
            own[k] = v
        end
        deal = own
    end
    return { index = item, key = key, quality = quality, name = name, level = gearKey and RankOf(kind) or nil, profit = margin, percent = margin and DealsUtils.Return(margin, price) or nil, kinds = held.kinds[item], gear = held.kinds[item] and gearKey or nil,
        rep = each, repStack = stack, repAt = trader, loAt = held.loAt[item], loStack = held.loStack and held.loStack[item] or nil, count = held.count[item], units = held.units[item], total = held.total[item], lo = held.lo[item],
        est = goes, sales = sold, gone = held.gone[item], soonest = held.soonest[item], traders = traders, deal = deal, seen = SeenOf(held, item),
        -- (The one lowest price is shown with when it was seen: its trader's scan. 2026-12-06, part C.)
        loSeen = held.loAt[item] and Scan.Record(held.loAt[item]) and Scan.Record(held.loAt[item]).at or nil,
        conf = conf, madeBy = goes and how or nil,
        -- (One to buy up is the item's matter, not a listing's: by what the item goes for at its lowest price's level, as before.)
        fast = DealsUtils.Fast(sold, rule), scalp = FinderUtils.Scalp(held.count[item], held.est[item] or nil, sold, held.gone[item], held.soonest[item], now, (FinderUtils.MadeBy(nil, held.traders[item]))),
        tier = DealsUtils.Tier(held.pace and held.pace[item], now), rank = TRADE_VALUE.sales(held, item) }
end

---The Market's row of one item, as the one table would show it (TradeRow), read off the index in
---hand: for an item's account in the log (gsl-explain, part B). Read-only; nil where the index is
---not in hand or lists none of it.
---@param itemText string an item's text in its scan
---@return table|nil row
function Finder.ItemRow(itemText)
    local held = Finder.Readable()      -- (release (b): the store's view)
    local item = held and not held.updating and held.byText[itemText] or nil
    if not item or held.count[item] < 1 then
        return nil
    end
    local row = TradeRow(held, item, Deals.Rule(), GetTimeStamp())
    if not row.deal then
        -- Why the index holds no deal of it, where it names a reason (FinderUtils.WHY_*; gsl-miss):
        -- the account's verdict line says it, and test/market_miss.lua sets it against a trader's results.
        -- (Or its judging waits for a view that shows its row: the lean-memory plan, P2. The merge of 0.33.7.)
        row.why = held.why and held.why[item] or (held.wait and held.wait[item] and FinderUtils.WHY_WAIT) or (row.madeBy == FinderUtils.WHY_FEW and FinderUtils.WHY_FEW) or nil
    end
    return row
end

---The one table: the items listed in the scans kept, cut by kind, price, category and name, the best by an order.
---Release (b) (the design's 5.2): read from the maintained Market store (MarketStoreActions), whose records are kept by
---its rounds item by item; today's index is no longer built. By the store's kept orders (MarketOrdersActions) where they
---are checked and have no move waiting: the order walked from the end the reading asks, a few dozen groups a look at the
---deadline, until `limit` rows are in. Else every record walked in steps, the best kept as the index's reading kept them.
---James, 2026-12-08 about 02:52: "it's fine if the screen we're looking at while a scan is happening is updated lazily.
---It's fine if data is slightly outdated." And of what he meant: "When I'd said lazy is ok I intended that each item can
---lazily be determined rather than the entire scan". So a row's figures are its record's as its round last left them,
---and the rows asked about for their judging are re-worked first (MarketStore.Rework), before the reading is made again.
---(An index stands only where a test set one, Finder.SetIndexForTests: the readings are held to it there.)
---@param spec table { kinds: string[], prices: string[], categories: table<string, boolean>|nil, words: string[]|nil, seenWithin: integer|nil (seconds: only what was seen for sale that lately), sort: string (a member of TRADE_SORTS), down: boolean, limit: integer, count: boolean|nil (every record walked, so `total` counts every match) }
---@param onProgress fun(fraction: number)|nil
---@param onDone fun(rows: table[], summary: table) summary: { scans, items, total (items that match among those walked), more (a kept order's walk stopped at its rows: more may match), deals, token }
---@return GuildSalesLedgerJob
---(`again`: the reading is one made again after the rows shown were asked about for their judging: P2.)
local firstReading = nil    -- the first reading of the store this UI load: its pool figures, for its one line
function Finder.Trade(spec, onProgress, onDone, again)
    local rule = Deals.Rule()
    local now = GetTimeStamp()
    local MS, MO = GSL.MarketStore, GSL.MarketOrders
    local fromIndex = index ~= nil
    if not fromIndex and not again and MS then
        -- (the design's 4.4: the rows shown at once from the records as they stand; every group re-worked by the pass.
        -- Guarded as every call into the store is: a throw sets it aside, MarketStore.Call)
        local okDue, due = pcall(MS.PassDue, now)
        if not okDue then
            MS.SetAside("PassDue", due)
        elseif due then
            MS.Call("WholePass", MS.WholePass, MS.Accepted() and GSL.Fmt("the Market's first reading %s after the last pass", QueryUtils.Span(now - (MS.Saved().at or 0)))
                or "the deal rule or the averages differ from the records'")
        end
    end
    local job
    local told = again and again.told or 0     -- (a reading made again goes on from how far the one before said it was)
    -- When the screen asked, and how long its reading stood in the queue before its first step (review-9 F1, W4: a
    -- reading behind another job waited, and no line said so: a job's busy line counts from its first step). Carried
    -- through every reading this one is carried on by.
    local timing = again and again.timing or { askedMs = GetGameTimeMilliseconds(), waitedMs = nil }
    local ask = TradeAsk(spec, rule)
    local wanted, anyKind, minTier, prices = ask.wanted, ask.anyKind, ask.minTier, ask.prices
    local categories, notCategories, patterns = ask.categories, ask.notCategories, ask.patterns
    local sortName = TRADE_VALUE[spec.sort] and spec.sort or "margin"
    local valueOf = TRADE_VALUE[sortName]
    local down = spec.down ~= false
    local limit = spec.limit or 1000
    local at, total = 0, 0
    local ids, scores, floor = {}, {}, nil
    -- With categories ticked, an item's category is asked of the game only where the item would be among the rows (the
    -- owner, 2026-12-06 19:00: "Whenever I turn off all the filters, it tends to consume a ton of memory, so there needs
    -- to be some way of handling that and cases like it"): a first question about an item costs add-on pool no
    -- collection gives back. One reading asks at most ASKS_MOST; past it the rows are those found so far, still the
    -- first of the full rows in order, and the rest are counted apart (`unasked`). The answers are kept by group number
    -- on the store's view (`held.category`) until a renumbering, as the index kept them on itself.
    local cut = categories ~= nil or notCategories ~= nil
    local ASKS_MOST = 1500
    -- Items between two looks at the deadline. A record's figures are decoded as they are read, a store item about
    -- 0.6 console ms (hitch_bench, est.): at 25 a look, 388 of a reading's 413 steps ran past their 12 ms.
    local LOOK = fromIndex and 200 or 8
    local want, unasked, walked, asked = limit, 0, 0, 0
    local unjudged, letGo, more = 0, false, false
    local held, nextG, blocked, gateTries = nil, nil, nil, 0
    local numbering = nil       -- the store's numbering the reading's groups are of (MarketStore.Token)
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
        for position = #ids, want + 1, -1 do
            scores[ids[position]] = nil
            ids[position] = nil
        end
        floor = #ids >= want and ids[#ids] or nil
    end
    ---@return boolean|nil whether the item's category is let through; nil where it is not known and not to be asked
    local function CategoryIn(item, askIt)
        held.category = held.category or {}
        local category = held.category[item]
        if not category then
            if not askIt then
                return nil
            end
            local link = StoreUtils.LinkOfKey((StoreUtils.ReadItem(held.text[item])))
            category = link and Finder.CategoryOf(link) or "other"
            held.category[item] = category
        end
        return not ((categories and not categories[category]) or (notCategories and notCategories[category]))
    end
    -- The walk of every record is over. With categories ticked, the best picked are asked in order until `limit` are in
    -- (a few a frame); true where the rows are known, false where it goes on.
    local function Ended(deadlineMs)
        if not cut then
            return true
        end
        if walked == 0 then
            Settle()
        end
        local kept = 0
        for position = 1, walked do
            if CategoryIn(ids[position], false) then
                kept = kept + 1
            end
        end
        while walked < #ids and kept < limit and asked < ASKS_MOST do
            walked = walked + 1
            local item = ids[walked]
            local known = held.category[item] ~= nil
            local inCut = CategoryIn(item, true)
            if not known then
                asked = asked + 1
                unasked = unasked - 1
                total = total + (inCut and 1 or 0)
            end
            kept = kept + (inCut and 1 or 0)
            if not known and walked % 50 == 0 and GetGameTimeMilliseconds() >= deadlineMs then
                return false
            end
        end
        if kept < limit and asked < ASKS_MOST and #ids >= want and want < held.n then
            -- Too few in among those picked, and more were left out: picked again, wider.
            want, at, total, unasked, walked, unjudged = want * 4, 0, 0, 0, 0, 0
            ids, scores, floor = {}, {}, nil
            return false
        end
        local rows = {}
        for position = 1, walked do
            if CategoryIn(ids[position], false) then
                rows[#rows + 1] = ids[position]
            end
        end
        ids = rows
        return true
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
            -- (Or a would-be deal whose judging waits for a view: let through, and judged where its row is shown. P2.)
            if wanted.deal and not ((DealOf(held, item) ~= nil or FinderUtils.Unjudged(held, item)) and (minTier == 0 or DealsUtils.Tier(held.pace and held.pace[item], now) >= minTier)) then
                return false
            end
            if wanted.fast and not DealsUtils.Fast(sold, rule) then
                return false
            end
            if wanted.scalp and not FinderUtils.Scalp(held.count[item], estimate, sold, held.gone[item], held.soonest[item], now, (FinderUtils.MadeBy(nil, held.traders[item]))) then
                return false
            end
        end
        if #prices > 0 then
            -- (By what the row shows: what its representative goes for, else its price for one. 0.32.0.)
            local each, _stack, _trader, _margin, _price, goes = RepOf(held, item)
            if not FinderUtils.InBands(goes or each, prices) then
                return false
            end
        end
        return true
    end
    local function Told(fraction)
        if onProgress then
            told = math.max(told, fraction)
            onProgress(told)
        end
    end
    job = Query.Enqueue({
        label = "the market's table",
        urgent = onProgress ~= nil,     -- the screen waits on it (QueryActions)
        Step = function(_job, deadlineMs)
            if not timing.waitedMs then
                timing.waitedMs = GetGameTimeMilliseconds() - timing.askedMs
            end
            if again and again.root.cancelled then
                letGo = true    -- the reading this one carries on was dropped by its screen
                return true
            end
            if Finder.Unbuilt() then
                _job.unbuilt = true     -- its reading threw twice in a row: nothing is tried until a scan changes (Finder.BuildThrew)
                return true
            end
            if held == nil then
                if not fromIndex then
                    -- (the store's entry guarded, as the readers' is: a throw sets it aside for the UI load in one line)
                    local okR, readable = pcall(MS and MS.Readable or function() return false end)
                    if not okR then
                        MS.SetAside("the Market's reading", readable)
                        readable = false
                    end
                    if not readable then
                        -- No record while scans are kept: the store is made from them now, the reading made again when
                        -- that round ends (as the first reading built the index through 0.54.0); else the screen says why.
                        local root = again and again.root or job
                        if not (again and again.made) and MS and MS.MakeNow(function()
                            if not root.cancelled then
                                Finder.Trade(spec, onProgress, onDone, { root = root, round = again and again.round or 1, asked = 0, told = told, made = true, timing = timing })
                            end
                        end, onProgress and function(fraction)
                            if not root.cancelled then
                                Told(SHARE_BUILD * fraction)     -- (the making, as the index's building had, the most of the bar)
                            end
                        end) then
                            letGo = true
                            return true
                        end
                        held = false        -- no records (being made, or the store set aside)
                        return true
                    end
                end
                -- Room in the add-on pool for the rows first: one collection a step at most before a refusal (never two
                -- in one frame: console-0540.md F1).
                blocked = Finder.NoRoom(ROWS_ROOM_MB, true)
                if blocked and gateTries < 2 then
                    gateTries, blocked = gateTries + 1, nil
                    GSL.Query.Collect(1)
                    return false
                end
                if blocked then
                    return true
                end
                if fromIndex then
                    held = index
                else
                    local okV, v = pcall(MS.ViewOf)
                    if not okV then
                        MS.SetAside("the Market's reading", v)
                        held = false
                        return true
                    end
                    held = v
                    held.scans = #Finder.TraderIds()
                    numbering = MS.Token()
                    local O = not spec.count and MO and MO.Usable() or nil
                    nextG = O and MO.Cursor(O, sortName, down) or nil
                    if not firstReading then
                        firstReading = { before = GSL.PoolMb(), root = again and again.root or job }
                    end
                end
            end
            -- (the first reading's highest pool, over every reading it is carried on by: made again after a judging at
            -- view, or after the store was made for it)
            if firstReading and not firstReading.said and firstReading.root == (again and again.root or job) then
                local pool = GSL.PoolMb()
                if pool and (not firstReading.most or pool > firstReading.most) then
                    firstReading.most = pool
                end
            end
            if numbering and MS.Token() ~= numbering then
                -- The groups were numbered again, or every scan forgotten, between two steps of this reading (an event's
                -- own frame, outside the queue): its group numbers mean nothing in the store as it stands now, so it is
                -- made again from the first record (review-7b W4: its rows were labelled with the new numbering's token).
                GSL.Count("marketReadAgainRenumbered")
                want, at, total, unasked, walked, asked, unjudged, more = limit, 0, 0, 0, 0, 0, 0, false
                ids, scores, floor = {}, {}, nil
                held, nextG, numbering = nil, nil, nil
                return false
            end
            if nextG then
                -- By the kept order: the groups come in the reading's order, so the first `limit` let through are the rows.
                local k = 0
                while #ids < limit do
                    local g, gone = nextG()
                    if g == nil then
                        if gone then
                            -- The kept orders were moved or dropped under this reading (review-7b C2): what it has
                            -- gathered is let go and every record walked instead, as a reading with no order to walk.
                            GSL.Count("marketOrdersGoneMidReading")
                            want, at, total, unasked, walked, unjudged = limit, 0, 0, 0, 0, 0
                            ids, scores, floor = {}, {}, nil
                            nextG = nil
                            return false
                        end
                        return true
                    end
                    k = k + 1
                    if g then
                        walked = walked + 1
                    end
                    -- (g false: a run of equal figures still being gathered, Orders.Cursor: no group yet, the deadline looked at)
                    if g and Matches(g) then
                        local inCut = true
                        if cut then
                            local known = held.category and held.category[g] ~= nil
                            if known or asked < ASKS_MOST then
                                inCut = CategoryIn(g, true)
                                asked = asked + (known and 0 or 1)
                            else
                                inCut = nil
                                unasked = unasked + 1
                            end
                        end
                        if inCut then
                            total = total + 1
                            ids[#ids + 1] = g
                            if FinderUtils.Unjudged(held, g) then
                                unjudged = unjudged + 1
                            end
                        end
                    end
                    if (g == false or k % LOOK == 0) and GetGameTimeMilliseconds() >= deadlineMs then
                        Told(math.min(0.99, #ids / math.max(1, limit)))
                        return false
                    end
                end
                more = true     -- stopped at its rows: more may match further on
                return true
            end
            local k = 0
            while true do
                if at >= held.n then
                    return Ended(deadlineMs)
                end
                at, k = at + 1, k + 1
                local inCut = Matches(at) and (not cut or CategoryIn(at, false))
                if inCut ~= false then
                    if inCut then
                        total = total + 1
                    else
                        unasked = unasked + 1
                    end
                    if FinderUtils.Unjudged(held, at) then
                        unjudged = unjudged + 1
                    end
                    scores[at] = valueOf(held, at)
                    if not floor or Better(at, floor) then
                        ids[#ids + 1] = at
                        if #ids >= 2 * want then
                            Settle()
                        end
                    else
                        scores[at] = nil
                    end
                end
                if k % LOOK == 0 and GetGameTimeMilliseconds() >= deadlineMs then
                    Told((again and again.made and SHARE_BUILD or 0) + (1 - (again and again.made and SHARE_BUILD or 0)) * at / math.max(1, held.n))
                    return false
                end
            end
        end,
        Done = function(_job, dropped)
            tradeJobs[job] = nil
            if (dropped and _job.error and not _job.cancelled and not letGo) or _job.unbuilt then
                -- A step threw (or threw twice before: Finder.BuildThrew): the reading made once more from the first
                -- item, or the table told in one line.
                local text = _job.unbuilt and Finder.Unbuilt() or Finder.BuildThrew(_job.error)
                if text then
                    onDone({}, { scans = #Finder.TraderIds(), items = 0, total = 0, deals = 0, listings = 0, unbuilt = text })
                else
                    Finder.Trade(spec, onProgress, onDone, { root = again and again.root or job, round = again and again.round or 1, asked = 0, told = told, timing = timing })
                end
                return
            end
            if dropped or letGo then
                return
            end
            if blocked then
                GSL.Count("marketNoRoom")
                GSL.Log("finder: market: not read: the add-on pool is at %.1f MB, and a table of rows needs about %d MB under the %d the game switches every add-on off at; %s", blocked,
                    ROWS_ROOM_MB, POOL_OFF_MB, GSL.MemText())
                onDone({}, { scans = #Finder.TraderIds(), items = 0, total = 0, deals = 0, listings = 0, noRoom = FinderUtils.NoRoomText(blocked, POOL_OFF_MB) })
                return
            end
            if held == false then
                -- No record to read: the store is being made from the scans by its rounds (MarketStore.MakeWanted), or it
                -- was set aside for this UI load after a fault; the screen says so rather than show an empty Market.
                local refusedMb = MS and not MS.Aside() and MS.MakeWanted() and MS.RefusedMb()
                if refusedMb then
                    -- (its round was refused room in the add-on pool: the screen says so, as the index's building did)
                    GSL.Count("marketNoRoom")
                    GSL.Log("finder: market: not read: the add-on pool is at %.1f MB, and making the store's records from the scans needs about 13 MB under the %d the game switches every add-on off at; %s", refusedMb, POOL_OFF_MB, GSL.MemText())
                    onDone({}, { scans = #Finder.TraderIds(), items = 0, total = 0, deals = 0, listings = 0, noRoom = FinderUtils.NoRoomText(refusedMb, POOL_OFF_MB) })
                    return
                end
                local why = MS and not MS.Aside() and MS.MakeWanted()
                GSL.Log("finder: market: not read: %s", why and ("the store's records are being made (" .. why .. ")")
                    or (MS and MS.Aside() and ("the store was put out of use after a fault (" .. tostring(MS.Aside()) .. ") and is not read this session; it is made again from the scans at the next login"))
                    or "the store holds no records")
                onDone({}, { scans = #Finder.TraderIds(), items = 0, total = 0, deals = 0, listings = 0,
                    unbuilt = (why and "Prices are being worked out from your scans; the Market shows them in a minute or two.")
                        or (MS and MS.Aside() and "Prices can't be read this session after a fault (it is in the log); they are worked out again at your next login.") or nil })
                return
            end
            Finder.failed = nil     -- (a reading that ended: the throws are no longer in a row)
            if not nextG then
                Settle()
            end
            -- The rows shown whose judging waits for a view (P2, at JUDGE): the game is asked about them now, their groups
            -- re-worked by the store first (their judgings ask nothing then), and this reading hands no rows on. Past
            -- JUDGE.rounds the rows stand as they are and the count says how many wait.
            local round = again and again.round or 1
            -- (release (b): a row whose group an event marked is re-worked before it is shown, with those waiting for their
            -- judging: "what is on screen is re-worked first, the rest in small background pieces" (James's "each item can
            -- lazily be determined rather than the entire scan", 2026-12-08))
            local marked = 0
            -- (a whole pass marks every group: its marks are no event's, and the rows stand as they are while it runs, the
            -- design's 4.4; re-working every row of every reading meanwhile was review-7b W3. The groups an event marked
            -- since the pass began are still told apart, MarketStore.IsMarked, and re-worked first: review-9 F2, a
            -- listing bought or found gone during the pass kept its row and its deal.)
            local eventMarks = not fromIndex
            if eventMarks then
                for _, item in ipairs(ids) do
                    if MS.IsMarked(item) then
                        marked = marked + 1
                    end
                end
            end
            if (unjudged > 0 or marked > 0) and round <= JUDGE.rounds then
                local askedNow, groups = 0, {}
                for _, item in ipairs(ids) do
                    local key = held.wait[item]
                    if askedNow < JUDGE.asks and eventMarks and MS.IsMarked(item) and not FinderUtils.Unjudged(held, item) then
                        groups[item] = true
                        askedNow = askedNow + 1
                    elseif askedNow < JUDGE.asks and FinderUtils.Unjudged(held, item) then
                        key = key or KeyLeftToAsk(held, item)
                        if key then
                            AskToJudge(key)
                        end
                        if fromIndex then
                            Adjusted(held, item)
                        else
                            groups[item] = true
                        end
                        askedNow = askedNow + 1
                    end
                end
                if askedNow > 0 then
                    GSL.Count("marketJudgedAgain")
                    local nextOne = { root = again and again.root or job, round = round + 1, asked = askedNow, told = told, timing = timing }
                    if fromIndex then
                        held.left = true
                        Finder.Trade(spec, onProgress, onDone, nextOne)
                    else
                        GSL.Log("finder: market: %d row(s) to show wait for their judging or an event marked them: their records re-worked first (reading %d of at most %d)", askedNow, round, JUDGE.rounds + 1)
                        MS.Rework(groups, function()
                            if not (nextOne.root and nextOne.root.cancelled) then
                                Finder.Trade(spec, onProgress, onDone, nextOne)
                            end
                        end)
                    end
                    return
                end
            end
            -- The rows are made in steps of a job of their own (release (b): a row's figures are decoded from its record as
            -- they are read, about 0.4 console ms a row by hitch_bench, an estimate; made here in the reading's last
            -- frame, 300 rows were a frame of about 120 ms at every sort and tick, where the index's rows took about 36).
            local root = again and again.root or job
            local rows, made, stale = {}, 0, false
            local rowsJob
            rowsJob = Query.Enqueue({
                label = "the market's rows",
                urgent = onProgress ~= nil,     -- the screen waits on it (QueryActions)
                next = true,                    -- (ahead of whatever was queued behind the reading: QueryActions' Enqueue)
                Step = function(_rowsJob, deadlineMs)
                    if root.cancelled then
                        return true
                    end
                    if numbering and MS.Token() ~= numbering then
                        stale = true    -- (numbered again or emptied since the walk: its groups mean nothing now)
                        return true
                    end
                    while made < #ids do
                        made = made + 1
                        rows[made] = TradeRow(held, ids[made], rule, now)
                        if made % 8 == 0 and GetGameTimeMilliseconds() >= deadlineMs then
                            return false
                        end
                    end
                    return true
                end,
                Done = function(_rowsJob, dropped)
                    tradeJobs[rowsJob] = nil
                    if root.cancelled then
                        return
                    end
                    if stale or (dropped and _rowsJob.error) then
                        -- (a step threw, as the reading's own may: once more from the first item, or the table told)
                        local text = (not stale) and Finder.BuildThrew(_rowsJob.error) or nil
                        if text then
                            onDone({}, { scans = #Finder.TraderIds(), items = 0, total = 0, deals = 0, listings = 0, unbuilt = text })
                        else
                            Finder.Trade(spec, onProgress, onDone, { root = root, round = again and again.round or 1, asked = 0, told = told, timing = timing })
                        end
                        return
                    end
                    if dropped then
                        return
                    end
                    GSL.Log("finder: market: %d of %d item(s) shown (%d match%s%s) by %s%s%s%s; %s; shown %d ms after the screen asked, %d of them waiting in the queue behind other jobs, in reading %d", #rows, held.n, total, more and " so far" or "", unasked > 0 and GSL.Fmt(", %d more not asked their category", unasked) or "", tostring(spec.sort),
                        anyKind and (", " .. FinderUtils.KindsLabel(spec.kinds)) or "", spec.words and (" for \"" .. table.concat(spec.words, " ") .. "\"") or "",
                        (categories or notCategories) and ", of categories ticked" or "",
                        fromIndex and GSL.Fmt("the index is %d s old", GetTimeStamp() - held.at)
                            or GSL.Fmt("the store's records, %d walked %s", walked + at, nextG and ("by its kept order " .. sortName) or "one by one (no kept order to walk)"),
                        GetGameTimeMilliseconds() - timing.askedMs, timing.waitedMs or 0, again and again.round or 1)
                    if asked >= ASKS_MOST then
                        GSL.Log("finder: market: %d categories asked, the most one reading asks; %d item(s) wait for a narrower reading or another order", asked, unasked)
                    end
                    if firstReading and firstReading.root == root and not firstReading.said then
                        Finder.FirstReadingLine(firstReading.most)
                    end
                    onDone(rows, { scans = held.scans, items = held.n, total = total, more = more or nil, unasked = unasked, unjudged = unjudged, deals = held.deals, listings = held.listings,
                        token = fromIndex and held.token or MS.Token() })
                end,
            })
            tradeJobs[rowsJob] = true       -- (Finder.ReadingWaits: a store round ends at its batch boundary meanwhile)
        end,
    })
    tradeJobs[job] = true       -- until its Done (Finder.ReadingWaits: a store round ends at its batch boundary meanwhile)
    return job
end

---The line after the first reading of the Market this UI load, to be set beside 0.54.0's on James's console (about 33 MB
---at load, 54 to 55 at its highest, about 50 after: console-0540.md, 2026-12-08), and a minute on, the pool again. James,
---2026-12-08: "Will our next release reduce memory by deleting the old data?"
---@param most number|nil the highest pool the reading's steps read
function Finder.FirstReadingLine(most)
    firstReading.said = true
    local MS = GSL.MarketStore
    local load, now = MS and MS.PoolAtLoad(), GSL.PoolMb()
    local function mb(v)
        return v and string.format("%.2f", v) or "?"
    end
    GSL.Log("store: the Market's first reading this session, from the store: the add-on pool %s MB at this add-on's load event, %s as it began, %s at its highest during it, %s as its rows were shown (0.54.0 built its index here: about 33, 54-55 at its highest, about 50 after)",
        mb(load), mb(firstReading.before), mb(most and now and math.max(most, now) or most or now), mb(now))
    zo_callLater(GSL.Guard("FinderFirstReadingMinute", function()
        GSL.Log("store: a minute after the Market's first reading: the add-on pool %s MB, the Lua heap %.1f MB", mb(GSL.PoolMb()), GSL.HeapMb())
    end), 60000)
end

---When the listing that represents a row of the Market runs out, whence its Age (after 0.33.3; the user,
---2026-12-06, about 21:25: "I think that we should add a column on the market table for age, which shows the
---age of that listing."): the index's (RepOf), asked when the row's cells are made rather than kept on the row,
---since a row of the index is a table of 32 fields and a 33rd doubled what each holds (0.40 to 0.62 MB for a
---reading of 300 under the stand-ins). Only where the index's representative is still the row's own listing
---(its price for one, stack and trader), so a row never shows the figures of two listings.
---@param row table Finder.Trade's
---@return integer|nil expiry nil where not known
function Finder.RepExpiry(row)
    local held = Finder.Readable()      -- (release (b): the store's view, as the row was read)
    if not (held and row.index and row.rep) then
        return nil
    end
    local each, stack, trader, _margin, _price, _goes, _kind, _gold, _deal, expiry = RepOf(held, row.index)
    if each ~= row.rep or stack ~= row.repStack or trader ~= row.repAt then
        return nil
    end
    return expiry
end

---Whether TSC's figure is set aside for an item of the index (FinderUtils.TscPart, packed by Settled):
---the mark its TSC line carries beside a row, as the tooltip's does (the merge of 0.35.0 into sales-first,
---point B: "TSC Price: 1.2K (6 d, any kind)").
---@param item integer|nil the item's place in the index
---@return string|nil "generic", "apart"
local function TscAsideAt(item, held)
    held = held or index
    if not (item and held and not held.updating and held.traders[item]) then
        return nil
    end
    return (select(6, FinderUtils.Basis(held.traders[item])))
end

---What the readers drawn as the cursor moves read: the index where one is held, else the maintained Market store's view
---where it holds records (release (a'), the design's 5.1.2: tooltips and the trader's deal marks read the store only
---while no index is held; James, 2026-12-08, of the two-step order: "Yea that sounds like a good plan"). An item the
---store holds no record of counts no listing there, and its reader takes today's path with no index.
---The store's entry is guarded (the second release gate's RC-A): a throw in MarketStore.Readable or MarketStore.ViewOf
---sets the store aside for the UI load (one line) and the reader takes today's path with no index. pcall of a named
---function makes nothing, so a read stays allocation-free; with an index held it is not reached.
---@return table|nil
local function StoreView(store)
    return store.Readable() and store.ViewOf() or nil
end
local function Readable()
    if index then
        return index
    end
    local store = GSL.MarketStore
    if not store then
        return nil
    end
    local ok, v = pcall(StoreView, store)
    if ok then
        return v
    end
    store.SetAside("Readable", v)
    return nil
end

-- Each reader that reads the store's view runs its body under pcall (the release gate's RC2): a fault the check at load
-- did not catch sets the store aside for the UI load (MarketStore.SetAside: one line) and the reader answers by today's
-- path with no index. With an index held nothing changes: the body runs as it stands, no pcall. pcall of a named
-- function makes nothing, so a tooltip's read stays constant time and allocation-free.
---@param label string
---@param err any
local function StoreFailed(label, err)
    GSL.MarketStore.SetAside(label, err)
end

---Whether TSC's figure is set aside for an item, for whoever judges a listing of it outside the Market
---(a trader's results, DealsActions' Judge): the index's mark where it holds the item; else of any kind
---by its key alone, which needs no sales (FinderUtils.TscGeneric). The merge of 0.35.0 into sales-first, point A.
---@param itemText string Finder.TextOfRow's
---@return string|nil "generic", "apart"
---Whether TSC's figure is set aside for a scan's listing's item (Finder.Details), off the store's view as every reader reads it.
local function TscAsideOfListing(record, row)
    local held = Readable()
    return TscAsideAt(held and record and row.item and held.byText[Scan.ItemsOf(record)[row.item] or ""] or nil, held)
end
local function TscAsideIn(held, itemText)
    local item = held and not held.updating and held.byText[itemText] or nil
    if item and (not held.isStore or held.count[item] > 0) then
        return TscAsideAt(item, held)
    end
    return FinderUtils.TscGeneric(itemText) and "generic" or nil
end
function Finder.TscAsideOf(itemText)
    local held = Readable()
    if held and held.isStore then
        local ok, aside = pcall(TscAsideIn, held, itemText)
        if ok then
            return aside
        end
        StoreFailed("TscAsideOf", aside)
        held = nil
    end
    return TscAsideIn(held, itemText)
end

---What the screen says beside an item of the one table.
---@param row table Finder.Trade's
---@param bare boolean|nil without the ledger's sales lines
---@return string
function Finder.TradeDetails(row, bare)
    local link = StoreUtils.LinkOfKey(row.key)
    -- No Seen line and no place beside the row (flowmkt, 2026-12-07; the values audit's V6): one set of lines for
    -- an item wherever it shows. The owner, 2026-12-07 02:40: "I think you can also, on a tooltip, remove scene
    -- and the location information for it. The stuff that pertains to a specific deal, like the most profitable
    -- deal, I don't think belongs on a tooltip for an individual item." (his "scene" is the Seen line). Those
    -- words took the two off an item's tooltip (Finder.TooltipLines) and left them here through 0.39.0; with
    -- 2026-12-07's "making sure all the values are correct and the same everywhere" they leave here too. The
    -- row's own Seen column has the time; the trader and its place are on the item's Listings page. For the
    -- words beside a Market row this supersedes his words of 2026-12-06 kept at FinderUtils.ItemWords ("right
    -- below the fair price should be all lowest price, the seen time for that lowest price", "all the rest of
    -- the data should also be correct, like the trader and the location for the most profitable one", "the
    -- location on one line and the guild name on the next line"), which stand quoted there.
    local tsc, tscWide = nil, nil
    if link then
        tsc, tscWide = GSL.Tooltip.TscShown(link)     -- (tscWide: a companion's piece's item-wide figure, said "(mismatch)": gsl-tsc)
    end
    return FinderUtils.TradeDetails(row, {
        now = GetTimeStamp(),
        stack = row.repStack,   -- what as many as that listing is of go for, after what one does
        tsc = tsc,     -- (TSC's figure under the Price line: 2026-12-06, part H)
        -- (and whether it takes no part: sales-first part 2; release (b): off the store's view, as the tooltip reads it)
        tscAside = (tscWide and GSL.TooltipUtils.MISMATCH) or TscAsideAt(row.index, Readable()),
        salesLines = (not bare) and link and { GSL.Tooltip.SellsLine(link) } or nil,     -- (one line, how often it sells: 2026-12-06, part D)
        bare = bare == true,
    })
end

---A listing a scan under way has passed, taken into its item's row of the Market.
---@param row table Finder.LiveRows'
---@param listing table Scan.Live's
---@param traderId integer the trader scanned
---@param known boolean the index holds the item
---@param rule table Deals.Rule's
local function FoldLive(row, listing, traderId, known, rule)
    row.liveCount, row.liveUnits, row.liveTotal = row.liveCount + 1, row.liveUnits + listing.stack, row.liveTotal + listing.price
    local stack = math.max(1, listing.stack)
    local each = listing.price / stack
    if not row.lo or each <= row.lo then
        -- (The item's lowest price now, kept beside the listing that represents the row as the index keeps it.)
        row.lo, row.loAt, row.loStack = each, traderId, listing.stack
    end
    -- The listing represents the row where it leaves more than the one that does (0.32.0; the
    -- user, 2026-12-06: "the one that represents the stack should actually be the most
    -- profitable"; through 0.31.0 where it was no dearer than the lowest known, and the row's
    -- deal was the best margin's whichever listing that was). What it leaves is set against
    -- what the row goes for where that is its own level's figure, so the two are compared by
    -- one figure; where the row has none (an item the index does not hold, or holds with no
    -- figure, or gear of another level) it is what its page judged it to leave, and the row
    -- goes for what the page judged it by. A tie goes to the cheaper for one; where neither
    -- leaves anything, the cheaper represents the row.
    local level = GearKeyOf(listing.text) and RankOf(listing.text) or nil
    local own = known and row.est ~= nil and level == row.level
    local margin = own and DealsUtils.Margin(listing.price, stack, row.est, KEEP_SHARE) or listing.margin
    local leaves, takes = row.profit, row.rep == nil
    if not takes and margin > 0 then
        takes = not leaves or leaves <= 0 or margin > leaves or (margin == leaves and each < row.rep)
    elseif not takes then
        takes = (not leaves or leaves <= 0) and each < row.rep
    end
    if takes then
        -- Everything the row shows of a listing is this one's: seen when its page was read.
        row.rep, row.repStack, row.repAt, row.repSeen, row.seen = each, listing.stack, traderId, listing.at, listing.at
        row.repExpiry = listing.expiry     -- (its end, whence its Age: after 0.33.3; a row of the index asks Finder.RepExpiry)
        row.profit, row.percent = margin, DealsUtils.Return(margin, listing.price)
        -- Gold only where what the row now shows it leaves is the deal floor or more (found in
        -- review, 2026-12-06; a call made for the user: a live row's gold goes by the Market's
        -- own figure, as a row of the index's does, and not by its page's). Every listing here
        -- is a deal by its page, which judges by the item's average; where the item's listings
        -- say it goes for less, the row showed a Profit under the floor in gold. Through 0.31.0
        -- such a row showed its page's larger margin in gold. A row that goes by its page's
        -- figure (`own` false) has the floor its page had: a fast seller's where it found one.
        local floor = (not own and listing.fast) and DealsUtils.Floor(rule.fastSales, rule) or DealsUtils.Floor(row.sales, rule)
        row.deal = margin >= floor and { margin = margin, price = listing.price, stack = listing.stack, trader = traderId, live = true } or nil
        if not own then
            -- What its page judged it by, from what it leaves (DealsUtils.Margin, the other way).
            row.est = (listing.margin + listing.price) / (stack * KEEP_SHARE)
        end
        if not known or row.kinds then
            -- (Gear of several kinds shows the kind of the listing that represents it.)
            local key, quality, name = StoreUtils.ReadItem(listing.text)
            row.key, row.quality = key, quality
            if known and level ~= row.level then
                -- Of another level than the row was: its name says so.
                local label = level and FinderUtils.RankLabel(level) or ""
                row.name, row.level = label ~= "" and GSL.Fmt("%s (%s)", name, label) or name, level
            end
        end
    end
    row.seen = row.seen or listing.at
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
---Taken in: the listing represents the row where it leaves more than the one that does (FoldLive;
---from 0.32.0, as a row of the index is represented by its most profitable listing), and the
---row's price, stack, place, Seen (now), Profit, % and gold are then that listing's; the item's
---lowest price beside them where it is no dearer than the lowest known. Its count is left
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
    -- (release (b): the store's view, read as the Market's rows were: Readable)
    local held = token and Readable() or nil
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
            FoldLive(row, listing, live.guildId, item ~= nil, rule)
        end
    end
    local admitted = {}
    for _, row in ipairs(rows) do
        row.count, row.units, row.total = math.max(row.count or 0, row.liveCount), math.max(row.units or 0, row.liveUnits), math.max(row.total or 0, row.liveTotal)
        -- (What the row leaves is its representative's, the index's or a listing just passed: FoldLive.)
        row.rank = DealsUtils.Rank(row.tier, row.deal and row.deal.margin, row.deal and row.deal.price)
        -- The reading's ticks and words, as Matches has them for an item of the index.
        local through = not (ask.patterns and not QueryUtils.ItemMatches(textOf[row], ask.patterns))
        if through and ask.anyKind then
            local wanted = ask.wanted
            -- (Its gold first, as Matches asks a deal held of an item of the index: found in review, 2026-12-06. Until then a white live row came through the Deals tick.)
            through = not ((wanted.deal and not (row.deal ~= nil and (ask.minTier == 0 or row.tier >= ask.minTier)))
                or (wanted.fast and row.fast ~= true)
                or (wanted.scalp and row.scalp ~= true))
        end
        if through and #ask.prices > 0 and not FinderUtils.InBands(row.est or row.rep, ask.prices) then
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
            local sellerName = last and Scan.SellerName(last, row.seller) or nil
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
            sellerName = listing.seller, seenAt = listing.at, margin = margin, deal = margin >= floor and not (sameLevel and item.few), live = true }   -- ("few" marks nothing: 2026-12-06, part C)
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

---How many listings the index holds of an item's text (0: none, or not held).
local function HeldCount(held, text)
    local item = held.byText[text]
    return item and held.count[item] or 0
end

---THE ITEM RESOLVER's by-id half (Finder.TextOfLink): an item whose id alone says what it is and whose own text the
---index holds no listing of is the entry held under that id with the same quality and name, whatever subtype and level
---its link carries (the craft bag hands `id:0:0:0` for what the scans file under `id:31:1:0` or `id:308:50:0`: console.log
---L32465-32474). Of several such entries, the one with the most listings kept: the scans file a listing under the text
---of its own link, so that is the entry most of the item's figures stand under (Query.Positions sums every form's sales;
---a price is one entry's). Nothing is made; a few comparisons in the id's places.
---@return string text the held entry's text, or the item's own where none is held
local function ByIdText(held, itemLink, text, keyLength, itemId)
    if HeldCount(held, text) > 0 then
        return text
    end
    -- (The id's places first: an item no scan holds under another form asks the game nothing, and leaves no answer.)
    local place = Store.PlaceOfId(itemId, text, keyLength, nil)
    if not place or not GSL.Item.IdSaysItem(itemLink) then
        return text
    end
    local dict, best, most = Store.Dict(), text, 0
    while place do
        local other = dict[place]
        local count = HeldCount(held, other)
        if count > most then
            best, most = other, count
        end
        place = Store.PlaceOfId(itemId, text, keyLength, place)
    end
    return best
end

---THE ITEM RESOLVER: the text of the item the ledger holds for a link, which every reader that turns a link into the
---held item asks (a tooltip's lines and figures, a button press's Fair Price, the item's card, Create Listing, the
---lookup's press and its seek). An item of the index goes by the text a scan keeps of it: its key, quality and name as a
---trader's row shows it (ScanActions' ItemName), made here the same way from a link: the exact text first; where the
---index holds no listing of it and the item's id alone says what it is (materials, reagents, furnishings, motifs, food:
---Item.IdSaysItem), the entry held under that id with the same quality and name (ByIdText). An item whose identity needs
---more than its id (a potion's effects, gear's trait and quality, a writ's task) is never matched by id.
---Cost: on an exact hit one look in the index (the item list's few places of the id); on a miss one more, the game asked
---the item's type (IdSaysItem), and for such an item the id's places compared by bytes. Nothing is made on either.
---@param itemLink string
---@return string|nil
function Finder.TextOfLink(itemLink)
    local key, itemId = StoreUtils.KeyOfLink(itemLink)
    if not key then
        return nil
    end
    local text = StoreUtils.ItemText(key, GetItemLinkDisplayQuality(itemLink), zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(itemLink)))
    local held = Readable()
    if not held then
        return text
    end
    if held.isStore then
        local ok, resolved = pcall(ByIdText, held, itemLink, text, #key, itemId)
        if ok then
            return resolved
        end
        StoreFailed("TextOfLink", resolved)
        return text
    end
    return ByIdText(held, itemLink, text, #key, itemId)
end

---The same text of a row of a trader's results, off the row itself: its quality and its name are
---in the game's own data of it, so the game is asked nothing (TextOfLink asks it twice a link).
---@param itemData table a search result as the game's list holds it
---@return string|nil
function Finder.TextOfRow(itemData)
    local key = type(itemData.itemLink) == "string" and StoreUtils.KeyOfLink(itemData.itemLink) or nil
    if not key then
        return nil
    end
    if type(itemData.displayQuality) == "number" and GSL.Scan and GSL.Scan.ItemName then
        return StoreUtils.ItemText(key, itemData.displayQuality, GSL.Scan.ItemName(itemData))
    end
    return Finder.TextOfLink(itemData.itemLink)
end

---The gear an item is a kind of, where the Market's index stands and holds it as gear of several
---kinds: for its listings from outside the Market (a trader's row), every kind's as its tooltip has them.
---@param itemLink string
---@return string|nil gear FinderUtils.GearKey's
function Finder.GearOfLink(itemLink)
    local held = Readable()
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
local function GoesForIn(held, itemText)
    local item = held and not held.updating and held.byText[itemText] or nil
    local goes, how = nil, nil
    if item and held.count[item] > 0 then
        -- (Gear: the price of the kind's own level, by the rule, every level alike. 2026-12-06.)
        goes, how = PriceAt(held, item, itemText)
    end
    if not goes or how == "few" then
        -- (A price made by one to four listings and no average is shown in the Market and
        -- judges nothing: never a deal mark. 2026-12-06.)
        return nil, nil
    elseif how == "listed" then
        return goes, "listed"
    elseif held.kinds[item] then
        return goes, "gear"
    end
    -- (2026-12-06, part C: the average itself as well: one price on every surface, so a trader's
    -- results judge by the index's figure, not by their own reckoning of the averages by the link.
    -- The user, 2026-12-06: "Everywhere throughout our add-on should definitely be using the same
    -- prices". Through part B nothing was handed over here.)
    return goes, "average"
end
function Finder.GoesFor(itemText)
    local held = Readable()
    if held and held.isStore then
        local ok, goes, how = pcall(GoesForIn, held, itemText)
        if ok then
            return goes, how
        end
        StoreFailed("GoesFor", goes)
        held = nil
    end
    return GoesForIn(held, itemText)
end

---The item of the index an item's text names, where its figures stand: always, but while the index is put right
---(`updating`) for an item that putting right is for (`touching`), whose figures stand half read until it ends. Through
---0.46.0 every item stood half read then, and each tooltip of an item the scans list read every scan kept: 20 to 30 ms
---on the Mac at the owner's scale, for every item hovered at a trader in the seconds after a scan (gsl-hitch).
---@param held table the index
---@param itemText string
---@return integer|nil item
local function StandingItem(held, itemText)
    local item = held.byText[itemText]
    if item and held.updating and not (held.touching and not held.touching[item]) then
        return nil
    end
    return item
end

---What the index holds of an item, in constant time: the index and the item's place in it, where the index is built, it
---has a listing of the item in the scans kept, and the item's figures stand (StandingItem's rule); else nothing. Nothing
---is read. Gear of several kinds is one item of the index by its name, so a kind the index does not hold by its own
---text is answered by its name's item (PriceAt prices the kind's own level there).
---@param itemText string Finder.TextOfLink's
---@return table|nil held the index
---@return integer|nil item
local function HeldItem(held, itemText)
    if not held then
        return nil, nil
    end
    local item = held.byText[itemText]
    if not item then
        local gearKey = GearKeyOf(itemText)
        local named = gearKey and held.byName[gearKey] or nil
        item = named and held.kinds[named] and named or nil
    end
    if not item or held.count[item] < 1 or (held.updating and not (held.touching and not held.touching[item])) then
        return nil, nil
    end
    return held, item
end

---The price of an item's kind as the index has it, how it was made and its confidence figure
---(PriceAt; 2026-12-06): for gear of several kinds the price of the kind's own level.
---This is what everything drawn as the cursor moves asks (an item's tooltip, the words beside a row, a column of the
---table): the index alone, in constant time. Where the index is not built or does not hold the item there is no figure,
---and nothing is read to find one (James, 2026-12-07, of 0.48.0 on his console: "There is definitely still stutter.";
---its log: every tooltip laid out with no index built took 28 to 36 ms for one item's read, and 77 the first).
---@param itemText string Finder.TextOfLink's
---@return number|nil goes nil where the index is not in hand, lists none of it, or has no price
---@return string|nil how "average", "listed" or "few"
---@return integer|nil figure the confidence figure, 1 to 99
---@return number|nil pace how fast it sells, as the Market's Sells column has it (DealsUtils.Tier reads it)
local function PriceAtIn(held, itemText)
    local item
    held, item = HeldItem(held, itemText)
    if not item then
        return nil, nil, nil, nil
    end
    local goes, how, figure = PriceAt(held, item, itemText)
    return goes, how, figure, held.pace and held.pace[item] or nil
end
function Finder.PriceAt(itemText)
    local held = Readable()
    if held and held.isStore then
        local ok, goes, how, figure, pace = pcall(PriceAtIn, held, itemText)
        if ok then
            return goes, how, figure, pace
        end
        StoreFailed("PriceAt", goes)
        held = nil
    end
    return PriceAtIn(held, itemText)
end

---How fast an item sells as the Market has it (review R1 of 0.33.0, blocker 1): when its
---second-newest sale known was, the guilds' and the listings a rescan found gone alike (the
---index's pace, DealsUtils.Tier). For the trader's results and a trader's Deals results, which
---counted the guilds' sales alone until then.
---@param itemText string Finder.TextOfLink's, or an item's text in its scan
---@return integer|nil pace nil where the index holds no pace of it
---@return boolean inHand the index is in hand and not being put right
local function PaceOfIn(held, itemText)
    if not held or held.updating then
        return nil, false
    end
    local item = held.byText[itemText]
    if held.isStore and not (item and held.count[item] > 0) then
        -- An item the Market store holds no record of takes today's path with no index (verify-4, FOR THE BUILDER 11;
        -- review-2, R1): not in hand, so its caller reads the listings gone between scans as today.
        return nil, false
    end
    return item and held.pace[item] or nil, true
end
function Finder.PaceOf(itemText)
    local held = Readable()
    if held and held.isStore then
        local ok, pace, inHand = pcall(PaceOfIn, held, itemText)
        if ok then
            return pace, inHand
        end
        StoreFailed("PaceOf", pace)
        held = nil
    end
    return PaceOfIn(held, itemText)
end

---A sale added to the ledger (Query.OnSaleAdded): the maintained Market store marks the item's group, re-worked by its
---next round (release (b): no index is put right; the design's 3). Nothing is made: a look-up by its text, and a mark.
---@param ledgerItem integer the item's place in the ledger's item list
function Finder.OnSaleAdded(ledgerItem)
    if GSL.MarketStore then
        GSL.MarketStore.Call("SaleAdded", GSL.MarketStore.SaleAdded, ledgerItem)
    end
end

---The guilds' sales of an item as the index counts them: the figure the Market's deal floor is asked with
---(DealsUtils.Floor; a fast seller's floor is the lower one). For a trader's Listings, so a listing is a deal there
---as on the Market (merge-0373, fix 2; the owner, 2026-12-07: "Just try to make it more consistent.").
---@param itemText string an item's text in its scan
---@return integer|nil sales nil where the index is not in hand or lists none of it
local function SalesOfIn(held, itemText)
    local item = held and not held.updating and held.byText[itemText] or nil
    return item and held.sales[item] or nil
end
function Finder.SalesOf(itemText)
    local held = Readable()
    if held and held.isStore then
        local ok, sales = pcall(SalesOfIn, held, itemText)
        if ok then
            return sales
        end
        StoreFailed("SalesOf", sales)
        held = nil
    end
    return SalesOfIn(held, itemText)
end

---How busy a trader is (2026-12-06, part G): FinderUtils.Traffic over the comparisons the gone
---records keep of its rescans. THE one figure the index weighs a trader's listings by, for every
---surface that weighs listings itself: a listing's weight is FinderUtils.WeightOf(
---FinderUtils.AgeOf(its scan's time, its expiry), Finder.TrafficOf(its trader)).
---@param traderId integer
---@return number|nil traffic 1 average; nil: no figure (a trader scanned once: weigh as average)
function Finder.TrafficOf(traderId)
    local record = GSL.Gone and GSL.Gone.Record(traderId) or nil
    return FinderUtils.Traffic(record and record.cmp or nil)
end

-- ---------------------------------------------------------------- one item's read (2026-12-06, part C)
--
-- The user, 2026-12-06: "Everywhere throughout our add-on should definitely be using the same
-- prices, whether it's the fair price or the lowest price." Every surface takes the one price,
-- the one average and the one lowest price: with the index in hand, the index's (PriceAt, `lo`,
-- `loAt`); with none, this read of the one item, which is the index's own reckoning run over that
-- item's listings alone (the plan's S3 and S5):
--   the average   the Estimator's, as the index takes it while it reads the scans: worked out of
--                 TSC's table, the guilds' totals and the sold figure, by the item's text, with
--                 no question to the game. (Through part B the tooltip and the Create Listing
--                 screen asked TSC by the link and its quality, Tooltip.FairPrice and
--                 MarketUtils.Reference, and one item's listings went by DealsUtils.Judge through
--                 FinderUtils.JudgeListed: four reckonings, which parted ways for gear.) For gear of
--                 several kinds, the lowest of the averages of the kinds of the level asked, as the
--                 index's `rankEst` begins (Level).
--   the price     FinderUtils.PriceOf over the item's current listings (FinderUtils.IsCurrent),
--                 each weighed by its age and its trader's traffic (FinderUtils.WeightOf), rising;
--                 kept where it is another figure than the average, or "few", as Going keeps it.
--   the lowest    the cheapest listing of another seller in the scans kept, with its trader and
--                 when that trader's scan saw it (the index's `lo` and `loAt`).
-- What it does not have of the index: a would-be deal's figure judged in full (JudgeOne asks the
-- game; where it lowers an item's average the index's figure is the lower), listings it took in
-- between scans, and the listings of an item past FinderUtils.LINE_MAX (the index prices such an
-- item by the dearest it keeps, this read by its true quarter mark: equal up to 1,000 current
-- listings). Its confidence counts the guilds' sales and not the listings that probably sold.
-- The player's place among a scan's sellers, for one item's read (gsl-hitch, 2026-12-07): [record] = { sellers' count of
-- blocks, its last block, the name, the place }, good while the record's sellers end as they did (a search adds a
-- seller at the end). Through 0.46.0 every read counted every seller of every scan kept to find it (ScanUtils.SellerPlace):
-- 85% of a tooltip's 30 ms on the Mac at the owner's 74 scans where the Market's index could not answer. Weak keys: a
-- scan let go takes its entry with it.
local sellerPlaces = setmetatable({}, { __mode = "k" })
---@param record table a scan
---@param me string
---@return integer place
local function SellerPlaceKept(record, me)
    local sellers = record.sellers
    local n = type(sellers) == "table" and #sellers or 0
    local kept = sellerPlaces[record]
    if kept and kept[1] == n and kept[2] == sellers[n] and kept[3] == me then
        return kept[4]
    end
    local place = Scan.SellerPlace(record, me)
    sellerPlaces[record] = { n, n > 0 and sellers[n] or nil, me, place }
    return place
end

local READ_KEPT_MS = 2000  -- one item's read is kept this long for the item under the cursor (readKept, above): a tooltip laid out again and again, the Create Listing screen's two prices

---@param text string an item's text
---@param names table PieceNames'
---@param signatures table
---@return number|nil goes the average, nil with none
---@return integer sold the guilds' sales of it in the Days counted
---@return boolean hasTsc
---@return number|nil low the lowest average of the kind for gear's level (TSC's lowest, the guilds', the sold figure)
---@param gonePrices table|nil by key, the prices of the listings gone that count as sales (Estimator's; sales-first)
local function AverageOfText(text, names, signatures, gonePrices)
    local work = Estimator({ items = { text } }, names, signatures, { tsc = 0, guild = 0 }, 0, true, gonePrices)
    local _estimate, _fast, sold, second, newest, goes, guildGoes, went, hasTsc, tscGoes, tscLow, anchor, tscAside = work(1)
    local low = DealsUtils.Lowest(tscLow, guildGoes, went)
    if goes and (not low or goes < low) then
        low = goes
    end
    -- (The eighth to tenth, the average's parts, for an item's account in the log: gsl-explain, part B.)
    return goes or nil, sold or 0, hasTsc == true, low, tscLow, second, newest, guildGoes, went, tscGoes, anchor, tscAside
end

---The sell rate of each key's listings gone that count as sold (GoneUtils.LikelySale), as the index
---reads it (gsl-demand, 2026-12-07): over the single records of every trader of another guild than
---the player's, each going against its own trader's watched hours (Gone.Demand), and over every line
---(2026-12-06, part D: an item's pace with no index in hand). A plain search of each block first
---(GoneUtils.Holds): only a block that holds a key is taken apart.
---(Through 0.37.2 counts back from now, of the traders whose scans are kept alone, a costlier listing
---gone with cheaper ones left among them (GoneUtils.PaceTime); through 0.33.0 `GoneTimesOf`, the newest
---two times a key.)
---@param keys table<string, boolean>|nil nil: every key (a trader's Deals results with no index in hand)
---@return table<string, number> key -> its rate (QueryUtils.PaceAddGoing's; DealsUtils.Tier's)
local function GonePaceOf(keys)
    local paces = {}
    local Gone, GoneUtils = GSL.Gone, GSL.GoneUtils
    if not Gone then
        return paces
    end
    local now = GetTimeStamp()
    local own, demand = Gone.OwnGuilds(), Gone.Demand()
    -- (For every item, the index's own reading apart, a key is looked up once a place; for a few keys, an
    -- item's own read, the keys' places alone are known and no key is made for another's: GoneUtils.KeysOnly.)
    local keyOf = keys and GoneUtils.KeysOnly() or GoneUtils.KeyCache()
    -- (A packed record begins with its item's place in the one item list: the keys' places are what a packed block is searched for.)
    local places = nil
    if keys then
        places = {}
        for key in pairs(keys) do
            local itemId = StoreUtils.ItemNumbers(key)
            for _, place in ipairs(itemId and Store.PlacesOfKey(key, itemId) or {}) do
                places[#places + 1] = GoneUtils.PlaceDigits(place)
                keyOf[place] = key
            end
        end
    end
    local traderId, watchedOf, lastWent = nil, nil, {}
    local function Take(key, stack, _price, goneAt, kind, windowHours)
        if (not keys or keys[key]) and stack >= 1 and GoneUtils.LikelySale(kind) then
            paces[key] = QueryUtils.PaceAddGoing(paces[key], (now - goneAt) / 3600 + (windowHours or 0) / 2, windowHours, watchedOf and watchedOf.x3, watchedOf and watchedOf.x28,
                lastWent[key] ~= traderId)
            lastWent[key] = traderId
        end
    end
    -- (Walked with no iterator made a record: GoneUtils.EachBlockDo. tip, 2026-12-07: GoneUtils.EachBlock made a
    -- table and a closure a trader's record, some 40 KB an item's read at the owner's scale, in its tooltip.)
    local function Block(block, blockKeys)
        if not keys or GoneUtils.Holds(block, keys, blockKeys and places or nil) then
            GoneUtils.Each(block, Take, blockKeys)
        end
    end
    for _, guildId in ipairs(Gone.GuildIds()) do
        traderId, watchedOf = guildId, demand.traders[guildId]
        GoneUtils.EachBlockDo(not own[guildId] and Gone.Record(guildId) or nil, keyOf, Block)
    end
    local function Line(key, _goings, sales, _middle, from, to)
        if sales > 0 and (not keys or keys[key]) then
            paces[key] = QueryUtils.PaceAddGoneLine(paces[key], sales, (now - GoneUtils.LineTime(from, to, now)) / 3600, demand.meanX28)
        end
    end
    if not places then
        Gone.EachLine(Line, keyOf)
        return paces
    end
    -- For a few keys (an item's own read: its tooltip's Sells), only the blocks of lines that hold one of their places
    -- are read (Gone.EachLineOf; gsl-hitch, 2026-12-07: through 0.46.0 every line of every span, some 15,000 at the
    -- owner's scale, for every tooltip).
    Gone.EachLineOf(places, Line, keyOf)
    return paces
end
Finder.GonePaceOf = GonePaceOf     -- (Finder.Deals, above it in this file, reads it so)


---One item's listings in the scans kept, walked a scan at a time: Finder.ReadItem's walk of every scan, in one go.
---@param itemText string
---@return table walk { listings (seven entries a listing), n, kinds, kindCount, Step(deadlineMs|nil): boolean done }
local function ListingWalk(itemText)
    GSL.Count("itemReadsWalked")
    local now, me = GetTimeStamp(), GetDisplayName()
    local gearKey = GearKeyOf(itemText)
    local walk = { listings = {}, n = 0, kinds = {}, kindCount = 0 }
    local listings, kinds = walk.listings, walk.kinds
    -- (Every listing taken by one function, its trader's and kind's figures in the locals it reads, as seven
    -- entries of one flat list. tip, 2026-12-07: through 0.37.1 a table a listing and a closure a block and
    -- place, some 215 KB of garbage a read at the owner's 127,711 listings, and an item's tooltip made that
    -- read for every item with no Market index in hand: the owner, 2026-12-07 about 01:15, "when hovering
    -- down items in my craft bag memory kept increasing I think".)
    local takeKind, takeTrader, takeScanAt, takeTraffic, takeSkip = nil, nil, 0, nil, 0
    local function Take(stack, price, expiry, seller)
        if expiry < now or stack <= 0 or price <= 0 or (takeSkip > 0 and seller == takeSkip) then
            return
        end
        if not kinds[takeKind] then
            kinds[takeKind], walk.kindCount = true, walk.kindCount + 1
        end
        local listingN = walk.n
        listings[listingN + 1], listings[listingN + 2], listings[listingN + 3], listings[listingN + 4] = price / stack, stack, expiry, takeTrader
        listings[listingN + 5], listings[listingN + 6], listings[listingN + 7] = takeScanAt, takeTraffic, takeKind
        walk.n = listingN + 7
    end
    -- (A scan in the packed form names its items in the one item list: the item's places there are
    -- found once for every such scan, with the three digits a packed listing of each begins with.)
    local packedPositions, digitsOf = nil, {}
    local traderIds, at = {}, 1
    for index, traderId in ipairs(Finder.TraderIds()) do
        traderIds[index] = traderId
    end
    -- Where the walk stands: the scan it is in (its record, items, form and the item's places there) and the next block.
    local record, items, packed, positions, blockAt = nil, nil, false, nil, 1
    ---Walk blocks of the scans until every one is walked, or the deadline is past (nil: none): a block of a scan's
    ---listings is the unit of work, as the index's reading has it.
    ---@param deadlineMs integer|nil
    ---@return boolean done
    function walk.Step(deadlineMs)
        while true do
            if not record then
                if at > #traderIds then
                    return true
                end
                local traderId = traderIds[at]
                at = at + 1
                record = Scan.Record(traderId)
                if record then
                    packed, items = ScanUtils.IsPacked(record), Scan.ItemsOf(record)
                    positions = packed and packedPositions or nil
                    if not positions then
                        positions = {}
                        if gearKey then
                            for position in pairs(FinderUtils.ItemsOfGearName(items, gearKey, RankOf)) do
                                positions[#positions + 1] = position
                            end
                            table.sort(positions)
                        else
                            for position, text in ipairs(items) do
                                if text == itemText then
                                    positions[#positions + 1] = position
                                end
                            end
                        end
                        if packed then
                            packedPositions = positions
                            for _, position in ipairs(positions) do
                                digitsOf[position] = StoreUtils.Digits(position, 3)
                            end
                        end
                    end
                    blockAt = 1
                    if #positions == 0 then
                        record = nil
                    else
                        takeSkip, takeTraffic, takeScanAt, takeTrader = SellerPlaceKept(record, me), Finder.TrafficOf(traderId), record.at or 0, traderId
                    end
                end
            else
                local block = record.blocks[blockAt]
                if not block then
                    record = nil
                else
                    blockAt = blockAt + 1
                    for _, position in ipairs(positions) do
                        takeKind = items[position]
                        if packed then
                            FinderUtils.EachPackedListingOf(block, digitsOf[position], record.t0, Take)
                        else
                            FinderUtils.EachListingOf(block, position, Take)
                        end
                    end
                end
            end
            if deadlineMs and GetGameTimeMilliseconds() >= deadlineMs then
                return not record and at > #traderIds
            end
        end
    end
    return walk
end

---One item's figures read off the scans kept, as the index would have them at `clock`. Every scan kept is walked for it:
---tens of milliseconds on a console, so it is for a button press (an item's card, Create Listing, an item's account in
---the log) and never for what is drawn as the cursor moves (Finder.PriceAt).
---@param itemText string Finder.TextOfLink's
---@param clock integer|nil what "current" is reckoned from: the index's moment for a comparison with it; now where nil
---@param noListings boolean|nil the scans kept are known to hold no listing of it: none is walked (Finder.ItemPrice)
---@param steps table|nil filled, where given, with what the read was made of (read-only; an item's account in the log):
---  listings { { each, stack, trader, scanAt, expiry, traffic, weight|nil (nil: not current) } }, average { goes, sold, hasTsc, guild, went, tsc },
---  guildPace and gonePace (a pace's counts, QueryUtils.PaceCount), guildNewest, weight, rule (FinderUtils.PriceOf's steps)
---@return table { price, how, conf, average, count, lo, loStack, loAt, loSeen, prices, weights, times, clock }
function Finder.ReadItem(itemText, clock, noListings, steps)
    local now = GetTimeStamp()
    clock = clock or now
    -- (The set pieces of its own names alone: PieceNamesOf. tip, 2026-12-07; through 0.37.1 PieceNames, every
    -- piece's name made a string, 192 KB a read at the owner's scale. Gear of several kinds, below, takes them all.)
    local gearKey, name = GearKeyOf(itemText)
    local names, signatures = PieceNamesOf(itemText, name)
    local walk = nil
    if not noListings then
        walk = ListingWalk(itemText)
        walk.Step(nil)
    end
    local listings, listingN, kinds, kindCount = walk and walk.listings or {}, walk and walk.n or 0, walk and walk.kinds or {}, walk and walk.kindCount or 0
    -- Gear of several kinds is one item where the index makes it one (GearVerdict); else the item
    -- is its own text alone, as the index keeps it.
    local several = gearKey ~= nil and kindCount > 1 and GearVerdict(name, itemText, names)
    if several then
        names, signatures = PieceNames()     -- (its kinds are read by their own names: PieceNamesOf, above)
    end
    local rank = several and RankOf(itemText) or nil
    local average, sold, hasTsc = nil, 0, false
    local tscGoes, tscAside, anchor = nil, nil, nil     -- (TSC's figure and whether it is set aside: FinderUtils.TscPart. Sales-first part 2. And the anchor.)
    -- (The listings gone that count as sales, each one's price for one: their count is the index's, and
    -- with the guilds' sales they give the median the price is anchored on. 2026-12-06, sales-first.)
    local gonePrices = {}
    if GSL.Gone then
        GSL.Gone.SoldCount(string.match(itemText, "^[^;]*"), GetTimeStamp(), gonePrices)
    end
    -- How fast it sells (2026-12-06, part D): the guilds' sales and the listings gone between scans
    -- that count as sales, as the index's pace is (their counts added: QueryUtils.PaceSum; through
    -- 0.33.0 the second-newest of their times, DealsUtils.Second); gear of several kinds the fastest
    -- of its kinds, as the index takes it.
    local salePace, pace = {}, nil
    if several then
        for kind in pairs(kinds) do
            local _goes, kindSold, _has, low, tscLow, second = AverageOfText(kind, names, signatures)
            salePace[kind] = second or false
            if RankOf(kind) == rank then
                if low and (not average or low < average) then
                    average = low
                end
                hasTsc = hasTsc or tscLow ~= nil
            end
            sold = math.max(sold, kindSold)
        end
        if not kinds[itemText] then
            local _goes, kindSold, _has, low, tscLow, second = AverageOfText(itemText, names, signatures)
            salePace[itemText] = second or false
            if low and (not average or low < average) then
                average = low
            end
            hasTsc, sold = hasTsc or tscLow ~= nil, math.max(sold, kindSold)
        end
    else
        local _low, _tscLow, second, newest, guildGoes, went
        average, sold, hasTsc, _low, _tscLow, second, newest, guildGoes, went, tscGoes, anchor, tscAside = AverageOfText(itemText, names, signatures, { [string.match(itemText, "^[^;]*")] = gonePrices })
        salePace[itemText] = second or false
        if steps then
            steps.average = { goes = average, sold = sold, hasTsc = hasTsc, guild = guildGoes, went = went, tsc = tscGoes, anchor = anchor }
            -- (From the storage rework a pace is counts, QueryUtils.PaceAddSale: the guilds' own, and their newest sale's time.)
            steps.guildPace, steps.guildNewest = second, newest
        end
    end
    -- Sales seen or inferred, as the index counts them: the guilds' and the listings gone that count
    -- as sales (FinderUtils.SoldOf, GoneUtils.CountsAsSale; gsl-miss). Through 0.33.6 the guilds' alone.
    sold = FinderUtils.SoldOf(sold, #gonePrices)
    if steps and steps.average then
        steps.average.sold = sold
    end
    local keys = {}
    for kind in pairs(salePace) do
        keys[StoreUtils.KeyOfItem(kind)] = true
    end
    local gonePaces = GonePaceOf(keys)
    for kind, guildPace in pairs(salePace) do
        local kindPace = QueryUtils.PaceSum(guildPace or nil, gonePaces[StoreUtils.KeyOfItem(kind)])
        if kindPace and (not pace or DealsUtils.Tier(kindPace) > DealsUtils.Tier(pace)) then
            pace = kindPace
        end
        if steps and kind == itemText then
            steps.gonePace = gonePaces[StoreUtils.KeyOfItem(kind)]     -- (the gone listings' counts: single records and folded lines)
        end
    end
    if steps then
        steps.listings = {}
    end
    local read = { average = average, count = 0, clock = clock, pace = pace }
    local current = {}
    local weight = 0
    -- (gsl-writconf: an item its listings alone price, no average of its own, no TSC price and fewer than MIN_SOLD known
    -- sales: a listing of it left unsold for days is a ceiling, `unsold` the cheapest such, and no part of its line.
    -- FinderUtils, "listings left unsold".)
    local alone, unsold = FinderUtils.ListingsAlone(average, hasTsc, sold), nil
    -- (gsl-demand: the watched traders of other guilds that list it, counted as the index counts them; the listings lie a trader at a time.)
    local carry, carryAt, carryOf = 0, nil, GSL.Gone and GSL.Gone.Demand().others or {}
    for at = 1, listingN, 7 do
        local each, stack, expiry, traderId, scanAt, traffic, kind = listings[at], listings[at + 1], listings[at + 2], listings[at + 3], listings[at + 4], listings[at + 5], listings[at + 6]
        if several or kind == itemText then
            if traderId ~= carryAt then
                carryAt, carry = traderId, carry + (carryOf[traderId] and 1 or 0)
            end
            read.count = read.count + 1
            if not read.lo or each < read.lo then
                read.lo, read.loStack, read.loAt, read.loSeen = each, stack, traderId, scanAt
            end
            local w = nil
            if (not several or RankOf(kind) == rank) and FinderUtils.IsCurrent(each, scanAt, expiry, average, clock) then
                w = FinderUtils.WeightAt(FinderUtils.AgeOf(scanAt, expiry), traffic, each, average)     -- (sales-first: one above the figure)
                if alone and FinderUtils.Unsold(w) then
                    if not unsold or each < unsold then
                        unsold = each
                    end
                    w = nil
                else
                    current[#current + 1] = { each, w, expiry - GSL.ListedUtils.DURATION_S }
                    weight = weight + w
                end
            end
            if steps then
                steps.listings[#steps.listings + 1] = { each, stack, traderId, scanAt, expiry, traffic, w }
            end
        end
    end
    read.pace = QueryUtils.PaceCarry(pace, carry)     -- (gsl-demand: its rate, shared out over those traders by DealsUtils.Tier)
    table.sort(current, function(a, b) return a[1] < b[1] end)
    read.prices, read.weights, read.times = {}, {}, {}
    for index, one in ipairs(current) do
        read.prices[index], read.weights[index], read.times[index] = one[1], one[2], one[3]
    end
    if steps then
        steps.weight, steps.rule = weight, {}
    end
    -- (The sales known of it, the guilds' and the listings gone that count as sales, as the index
    -- counts them: with three or more the listings lift its price no higher than its third
    -- cheapest. 2026-12-06, fair-price.)
    local going, how = FinderUtils.PriceOf(read.prices, average, read.weights, steps and steps.rule or nil, sold)
    if unsold then
        going, how = FinderUtils.UnderUnsold(going, how, unsold)
        if steps then
            steps.rule.unsold, steps.rule.result, steps.rule.how = unsold, going, how
        end
    end
    if how == FinderUtils.FEW or (how == "listed" and going ~= average) then
        read.price, read.how = going, how
    elseif average then
        read.price, read.how = average, "average"
    elseif tscAside and tscGoes then
        read.price, read.how = tscGoes, "average"     -- (nothing else prices it: it stays priced by TSC)
    end
    read.tscAside = tscAside
    -- (Whether its price is anchored on its known sales, as the index's packed bit says: Create Listing's base. Gap 2.)
    read.anchored = anchor ~= nil or nil
    if read.price and read.count > 0 then
        read.conf = FinderUtils.Confidence(weight, sold, hasTsc, average)
    end
    return read
end

---THE price, average and lowest price of an item for every surface (2026-12-06, part C): the
---index's where it is in hand and holds the item (PriceAt; its `lo`, `loAt`), else one item's read
---(Finder.ReadItem) at the moment, kept for the item last asked about (READ_KEPT_MS) and let go when
---the scans change.
---A read of one item as every surface takes it: priced by TSC's figure set aside and nothing else, it has no price, as
---the index's Settled has it (gsl-pricebits, 2026-12-07, the owner's words there; ReadItem's own figure stays its
---`read=` in an account).
---@param result table Finder.ReadItem's
---@return table result
local function Settled(result)
    if result.tscAside and result.how == "average" and result.average == nil then
        result.price, result.how, result.conf = nil, nil, nil
    end
    return result
end

---@param itemText string Finder.TextOfLink's
---@return table { price, how, conf, average, lo, loAt, loSeen, fromIndex } price nil where nothing is known
---(For a button press: where the index does not answer, every scan kept is read in the caller's frame. What is drawn as
---the cursor moves asks the index alone: Finder.PriceAt.)
local function ItemPriceIn(held, itemText)
    local item = held and StandingItem(held, itemText) or nil
    if item and held.count[item] > 0 then
        local price, how, figure = PriceAt(held, item, itemText)
        local loAt = held.loAt[item]
        local record = loAt and Scan.Record(loAt) or nil
        local average = how == "average" and price or (how == "listed" and held.avg[item]) or nil
        -- (And whether the price is anchored on its known sales: Create Listing names its base "Sales". The merge of 0.35.0 into sales-first, gap 2.)
        local _traders, _figure, _how, _hasTsc, anchored, tscAside = FinderUtils.Basis(held.traders[item])
        return { price = price, how = how, conf = figure, average = average, anchored = anchored or nil, tscAside = tscAside, lo = held.lo[item], loStack = held.loStack[item], loAt = loAt, loSeen = record and record.at or nil, fromIndex = true, clock = held.at,
            pace = held.pace and held.pace[item] or nil,
            -- (its count of listings too, as the walk of every scan gives it, so a button press and a tooltip's Listings line
            -- say the same: release (b), where an item the store holds is answered from it)
            count = held.count[item] }
    end
    local now, nowMs = GetTimeStamp(), GetGameTimeMilliseconds()
    -- (Kept for the same item while nothing it rests on has changed: the scans (OnScans lets it go),
    -- the guilds' totals (their revision) and the number of scans kept; and two seconds at most.)
    local revision, scans = Query.Revision(), #Finder.TraderIds()
    if readKept and readKept.text == itemText and readKept.revision == revision and readKept.scans == scans and nowMs - readKept.atMs <= READ_KEPT_MS and nowMs >= readKept.atMs then
        GSL.Count("itemReadsKept")
        return readKept.result
    end
    local startedMs = GetGameTimeMilliseconds()
    -- (An index in hand, right and with no listing taken in since, has read every scan kept: a text
    -- it does not hold, of no gear name it holds as several kinds, has no listing there, so the walk
    -- of every scan is skipped. Review R3 of 0.33.0, F1: until then 44 KB and 3.2 ms a tooltip at six
    -- scans, 149 KB and 11 ms at 21, in the tooltip's hook, outside the jobs' pacing.)
    -- (gsl-hitch, 2026-12-07: whatever came in since the index was right (`left`: a sale, a listing bought or found gone,
    -- one a search took in) is of an item it holds, but for an item it has not met that a search took in (`met`). Through
    -- 0.46.0 `left` alone had every such tooltip walk every scan kept: 30 ms on the Mac at the owner's 178,000 listings,
    -- a frame of 100 ms and more on his console for each item hovered in his bank. James, 2026-12-07 about 19:45: "It was
    -- just stuttering while I was navigating up and down, hovering over different items.")
    local stands = held and not held.updating and not item and not (held.met and held.met[itemText])
    -- (Release (b): the store's view stands for every listing kept only where its item lookup is made, so a text it does
    -- not find is no text of the item list's, and no round waits on a text marked: MarketStore.TextWaits.)
    if stands and held.isStore then
        stands = GSL.Store.LookupHeld() and not GSL.MarketStore.TextWaits(itemText)
    end
    local gearKey = stands and GearKeyOf(itemText)
    local noListings = stands and not (gearKey and held.byName[gearKey] and held.kinds[held.byName[gearKey]]) or false
    local result = Settled(Finder.ReadItem(itemText, now, noListings))
    GSL.Count("itemReads")
    GSL.Count("itemReadMs", GetGameTimeMilliseconds() - startedMs)
    readKept = { text = itemText, atMs = nowMs, revision = revision, scans = scans, result = result }
    return result
end
function Finder.ItemPrice(itemText)
    local held = Readable()
    if held and held.isStore then
        local ok, result = pcall(ItemPriceIn, held, itemText)
        if ok then
            return result
        end
        StoreFailed("ItemPrice", result)
        held = nil
    end
    return ItemPriceIn(held, itemText)
end

-- ---------------------------------------------------------------- one item's flow, on demand
-- The second half of the demand model (gsl-flowbuild, 2026-12-07; QueryUtils, "the flow"): the wait at
-- a price for ONE item, worked when a card, the listing screen or an item's account asks, never per
-- row or per frame (the read behind it walks every scan kept: about 0.4 s for 91 listings in the
-- owner's log). The owner, 2026-12-07 about 03:30: "I want to be able to determine, if I listed a
-- competitive price, how long I can expect to wait for the item to sell if it's in a high-traffic
-- area."
-- Its line is the item's current listings of other sellers (FinderUtils.IsCurrent, as its price reads
-- them), cheapest first, each with its trader's share of a busy trader's traffic (QueryUtils.FlowShare
-- of GoneUtils.Demand's figures: the first half's, no second way). Nothing is kept of it.

---@param itemText string Finder.TextOfLink's
---@param given table|nil what a caller has in hand, so nothing is read twice: { shown = Finder.ItemPrice's, steps = Finder.ReadItem's steps, pace, now }
---@return table flow { fair, conf, pace, at (the moment), busy, line (QueryUtils.FlowAhead's), rows { { each, share, stack, trader, stood hours, busy } }, and where it has a Fair Price:
---  ahead, cheaper, tied (at Fair), wait, w1, proven (nil with no rate), quiet (listings counted under one), stood { hours, each }|nil (the oldest at or under Fair at a busy trader) }
function Finder.Flow(itemText, given)
    given = given or {}
    GSL.Count("flowReads")
    local now = given.now or GetTimeStamp()
    local shown = given.shown or Finder.ItemPrice(itemText)
    local steps = given.steps
    if not steps then
        steps = {}
        Finder.ReadItem(itemText, shown.clock or now, false, steps)
    end
    local demand = GSL.Gone and GSL.Gone.Demand() or nil
    local busy = demand and demand.busy or nil
    local rows, quiet = {}, 0
    for _, one in ipairs(steps.listings or {}) do
        if one[7] then      -- (current: one of those that say what the item goes for)
            local at = demand and demand.traders[one[3]] or nil
            local traffic = at and at.traffic or nil
            local share = QueryUtils.FlowShare(traffic, busy)
            if share < 1 then
                quiet = quiet + 1
            end
            rows[#rows + 1] = { one[1], share, one[2], one[3], (now - FinderUtils.ListedAt(one[5])) / 3600, traffic ~= nil and busy ~= nil and traffic >= busy }
        end
    end
    table.sort(rows, function(a, b)
        if a[1] ~= b[1] then
            return a[1] < b[1]
        end
        return a[5] > b[5]
    end)
    local line = { n = #rows }
    for k, row in ipairs(rows) do
        line[2 * k - 1], line[2 * k] = row[1], row[2]
    end
    local flow = { fair = shown.price, conf = shown.conf, pace = given.pace or shown.pace, at = now, busy = busy, line = line, rows = rows, quiet = quiet }
    local fair = flow.fair
    if fair then
        flow.wait, flow.ahead, flow.cheaper, flow.tied, flow.w1, flow.proven = Finder.FlowAt(flow, fair)
        for _, row in ipairs(rows) do
            if row[1] <= fair and row[6] and (not flow.stood or row[5] > flow.stood[1]) then
                flow.stood = { row[5], row[1] }
            end
        end
    end
    -- Its sales, one by one (QueryUtils.FlowRecent's list): the guilds' of the Days counted where the caller has
    -- them (`given.sales`, Query.Sales' rows: a single sale, or a line a day with its sales, units and gold), and
    -- its listings gone that count as sold (Gone.FlowSales). A going seen in one scan under BARGAIN x Fair is a
    -- bargain taken and set aside (amendment 5).
    -- (And the stacks they were of, for the middle stack a bought stack resells by: amendment 6. A folded line of the
    -- guilds' says its units over its sales; a gone line keeps no stack.)
    -- (And, as they are read, the two sides of the price's speed, made by the one fold: amendment 2. The guilds'
    -- single sales of a side are one line, their gold over their units; its listings gone one line, their middle
    -- price; a line a day is a line. And three diagnostics for the account: supply, ages, old dear goings.)
    local FLOW = QueryUtils.FLOW
    local sales, bargains = { n = 0 }, 0
    local stacks, stacksN = {}, 0
    local recentSide, olderSide = QueryUtils.FlowSide(), QueryUtils.FlowSide()
    local function SideOf(hoursAgo)
        return hoursAgo <= FLOW.RECENT_H and recentSide or (hoursAgo <= FLOW.REACH_H and olderSide or nil)
    end
    -- [side] = { gold, units, sales, ages } of the guilds' single sales; { prices, ones, ages } of the listings gone
    local guildOf = { [recentSide] = { 0, 0, 0, 0 }, [olderSide] = { 0, 0, 0, 0 } }
    local goneOf = { [recentSide] = { {}, {}, 0 }, [olderSide] = { {}, {}, 0 } }
    local soldAges, dear, goneLately = {}, 0, 0
    local function Sale(hoursAgo, each, count, stack)
        local n = sales.n + 1
        sales.n, sales[3 * n - 2], sales[3 * n - 1], sales[3 * n] = n, hoursAgo, each, count
        if stack then
            stacks[#stacks + 1], stacksN = { stack, count }, stacksN + count
        end
    end
    for _, sale in ipairs(given.sales or {}) do
        local folded = sale.line
        if folded then
            if (folded.units or 0) > 0 and (folded.sales or 0) > 0 then
                local hoursAgo = math.max(0, (now - GSL.GoneUtils.LineTime(folded.from, folded.to, now)) / 3600)
                Sale(hoursAgo, folded.gold / folded.units, folded.sales, folded.units / folded.sales)
                local side = SideOf(hoursAgo)
                if side then
                    QueryUtils.FlowSideAdd(side, folded.gold / folded.units, folded.sales, hoursAgo)
                end
            end
        elseif sale[4] then
            local hoursAgo, units = math.max(0, (now - sale[4]) / 3600), math.max(1, sale[2])
            Sale(hoursAgo, sale[3] / units, 1, units)
            local of = guildOf[SideOf(hoursAgo) or false]
            if of then
                of[1], of[2], of[3], of[4] = of[1] + sale[3], of[2] + units, of[3] + 1, of[4] + hoursAgo
            end
        end
    end
    if GSL.Gone and GSL.Gone.FlowSales then
        GSL.Gone.FlowSales(string.match(itemText, "^[^;]*"), now, function(each, stack, hoursAgo, windowHours, stoodHours)
            if fair and hoursAgo <= FLOW.RECENT_H and each <= fair * FLOW.DIAG.SUPPLY then
                goneLately = goneLately + 1
            end
            if fair and each >= fair * FLOW.DIAG.SUPPLY and stoodHours >= FLOW.DIAG.DEAR_H then
                dear = dear + 1
            end
            if fair and each >= fair * FLOW.BARGAIN and each <= fair then
                soldAges[#soldAges + 1] = stoodHours + windowHours / 2
            end
            if fair and not QueryUtils.FlowCounts(each, fair, stoodHours, windowHours) then
                bargains = bargains + 1
            else
                Sale(hoursAgo, each, 1, stack)
                local of = goneOf[SideOf(hoursAgo) or false]
                if of then
                    of[1][#of[1] + 1], of[2][#of[2] + 1], of[3] = each, 1, of[3] + hoursAgo
                end
            end
        end, function(count, middle, hoursAgo)
            Sale(hoursAgo, middle, count)
            local side = SideOf(hoursAgo)
            if side then
                QueryUtils.FlowSideAdd(side, middle, count, hoursAgo)
            end
        end)
    end
    for _, side in ipairs({ recentSide, olderSide }) do
        local guild, went = guildOf[side], goneOf[side]
        if guild[3] > 0 then
            QueryUtils.FlowSideAdd(side, guild[1] / guild[2], guild[3], guild[4] / guild[3])
        end
        if #went[1] > 0 then
            QueryUtils.FlowSideAdd(side, GSL.GoneUtils.MiddleOf(went[1], went[2]), #went[1], went[3] / #went[1])
        end
    end
    flow.sales, flow.bargains = sales, bargains
    stacksN = math.floor(stacksN + 0.5)
    flow.soldStack = stacksN >= 1 and QueryUtils.FlowMiddle(stacks, stacksN) or nil
    flow.recentSide, flow.olderSide = recentSide, olderSide
    flow.speed, flow.speedDays = QueryUtils.FlowSpeed(recentSide, olderSide)
    flow.step = QueryUtils.FlowStep(flow.speed)
    -- DIAGNOSTICS (the router's call a: they stay in the account's line; no figure and no surface reads them):
    -- supply at or under 1.1 x Fair now against two days ago (those standing now that are older, and those that went
    -- since and count as sold); the ages of competitive listings (BARGAIN to 1 x Fair) sold and standing; the old dear
    -- goings (1.1 x Fair or more, stood a week or more: a sale in a rising market, or a take-down: it cannot be told).
    if fair then
        local supplyNow, supplyThen, standAges = 0, goneLately, {}
        for _, row in ipairs(rows) do
            if row[1] <= fair * FLOW.DIAG.SUPPLY then
                supplyNow = supplyNow + 1
                if row[5] > FLOW.RECENT_H then
                    supplyThen = supplyThen + 1
                end
            end
            if row[1] >= fair * FLOW.BARGAIN and row[1] <= fair and row[2] >= FLOW.DIAG.WHOLE then
                standAges[#standAges + 1] = row[5]
            end
        end
        table.sort(soldAges)
        table.sort(standAges)
        flow.diag = { supplyNow = supplyNow, supplyThen = supplyThen, soldAges = soldAges, standAges = standAges, dear = dear }
    end
    if fair then
        flow.clear, flow.room = QueryUtils.FlowClear(line, fair, flow.proven)
        flow.recent, flow.recentN, flow.recentHow = QueryUtils.FlowRecent(sales)
        flow.now = QueryUtils.FlowNow(flow.clear, flow.recent)
        flow.confNow = QueryUtils.FlowConfidence(flow.conf, flow.now, fair)
    end
    return flow
end

---One item's flow with its guilds' sales read off the ledger first (a job on the add-on's queue, as an
---item's account reads them): for a card and the listing screen, which have no sales in hand.
---@param target table { key, quality, name, gear, item|nil } the item, as an item's account names it (Explain.Opened)
---@param itemText string Finder.TextOfLink's
---@param onDone fun(flow: table) Finder.Flow's, once the sales are read; at once where the ledger holds no sale of it
function Finder.FlowAsk(target, itemText, onDone)
    local position = target.item
    if position == nil and target.key then
        position = Finder.LedgerItem(target)
    end
    if not position then
        onDone(Finder.Flow(itemText, { sales = {} }))
        return
    end
    local now = GetTimeStamp()
    local days = GSL.Fixed.tooltipDays     -- (the Days counted, fixed by the lean pass: 7)
    Query.Sales({ since = now - days * 86400, item = position, sort = "newest", limit = 1000 }, nil, GSL.Guard("FlowSales", function(rows)
        onDone(Finder.Flow(itemText, { sales = rows or {} }))
    end))
end

---The wait at any price, asked of a flow in hand (the listing screen's own price as it is stepped).
---@param flow table Finder.Flow's
---@param price number for one
---@param skip integer|nil a listing left out: its place in the line
---@return number|nil wait hours a listing at `price` can expect at a busy trader; nil with no rate
---@return number ahead those ahead of it by traffic
---@return integer cheaper
---@return integer tied
---@return number|nil w1
---@return number|nil proven
function Finder.FlowAt(flow, price, skip)
    local ahead, cheaper, tied = QueryUtils.FlowAhead(flow.line, price, skip)
    local wait, w1, proven = QueryUtils.FlowWait(flow.pace, ahead)
    return wait, ahead, cheaper, tied, w1, proven
end

---One item's flow by its link, for the Create Listing screen and an item's card (each makes one call): asked
---once an item, never per row or per frame. One line of the log says what was read.
---@param itemLink string
---@param onDone fun(flow: table) Finder.Flow's
---@return boolean asked
function Finder.FlowOfLink(itemLink, onDone)
    local text, key = Finder.TextOfLink(itemLink), GSL.Item.HeldKeyOfLink(itemLink, true)
    if not (text and key) then
        return false
    end
    local askedMs = GetGameTimeMilliseconds()
    Finder.FlowAsk({ key = key }, text, function(flow)
        local Num, Span = GSL.ExplainUtils.Num, QueryUtils.Span
        -- (Spans compact, as every span a player or the log reads: through 0.56.3 this wrote raw hours, "waits
        -- 93.2489h behind", "40.5h at 700". The wait and the oldest's age are hours; Span takes seconds.)
        GSL.Log("flow: %s: Fair Price %s, a listing there waits %s behind %s by traffic (%s cheaper, %s tied) of %s listed; goes for now %s; speed %s %% a day; oldest unsold at or under it at a busy trader %s; %d ms after it was asked for",
            tostring(key), Num(flow.fair), flow.wait and Span(flow.wait * 3600) or "-", Num(flow.ahead), Num(flow.cheaper), Num(flow.tied), Num(flow.line.n), Num(flow.now), Num(flow.speed),
            flow.stood and (Span(flow.stood[1] * 3600) .. " at " .. Num(flow.stood[2])) or "-", GetGameTimeMilliseconds() - askedMs)
        onDone(flow)
    end)
    return true
end

---The Create Listing screen's rows of a flow in hand at the price shown (DealsUtils.FlowRows; ListingActions makes
---one call a change of the price): arithmetic over the item's line, nothing read.
---@param flow table Finder.Flow's
---@param each number the price for one
---@return table DealsUtils.FlowRows'
function Finder.FlowRows(flow, each)
    local wait, ahead, cheaper, tied = Finder.FlowAt(flow, each)
    local nowWait = flow.now and each > flow.now and (Finder.FlowAt(flow, flow.now)) or nil
    return DealsUtils.FlowRows({ price = each, wait = wait, ahead = ahead, cheaper = cheaper, tied = tied, speed = flow.speed, now = flow.now, nowWait = nowWait })
end

---The card's lines of a flow in hand (DealsUtils.FlowCard; CardActions makes one call), and, where the card was
---asked from a listing, that listing judged by flow in the deal's own words (DealsUtils.FlowDealWords).
---@param flow table Finder.Flow's
---@param itemLink string|number|nil the item (its TSC figure and the guilds' sales are read by it); a number: TSC's figure itself
---@param bought table|nil { each, stack } the listing the card was asked from
---@return string[]
function Finder.FlowCard(flow, itemLink, bought)
    local tsc = type(itemLink) == "number" and itemLink or (type(itemLink) == "string" and GSL.Tooltip.TscPrice(itemLink)) or nil
    local lines = DealsUtils.FlowCard({ fair = flow.fair, wait = flow.wait, ahead = flow.ahead, cheaper = flow.cheaper, tied = flow.tied, now = flow.now, recent = flow.recent, conf = flow.conf, confNow = flow.confNow,
        speed = flow.speed, recentSide = flow.recentSide, olderSide = flow.olderSide, tsc = tsc })
    if bought and bought[1] and flow.fair then
        local _guild, guildSales = nil, nil
        if type(itemLink) == "string" then
            _guild, guildSales = Query.GuildAverage(itemLink)
        end
        lines[#lines + 1] = DealsUtils.FlowDealWords(Finder.FlowDeal(flow, bought[1], bought[2] or 1, nil, guildSales), flow.now)
    end
    return lines
end

---One listing of the item judged as a question of flow (DealsUtils.Flow), the listing found in the
---flow's line so it is left out of those ahead of its own resale.
---@param flow table Finder.Flow's
---@param each number the listing's price for one
---@param stack integer
---@param trader integer|nil its trader
---@param guildSales integer|nil the guilds' sales of the item (the floor's)
---@return table DealsUtils.Flow's verdict; `skip` nil where the listing is not in the line (bought since, or not current)
function Finder.FlowDeal(flow, each, stack, trader, guildSales)
    local skip = nil
    for k, row in ipairs(flow.rows) do
        if math.abs(row[1] - each) < 1e-6 and row[3] == stack and (trader == nil or row[4] == trader) then
            skip = k
            break
        end
    end
    return DealsUtils.Flow(flow, math.floor(each * stack + 0.5), stack, skip, guildSales, GSL.Deals.Rule(), KEEP_SHARE)
end

---The flow's lines of an item's account in the log (ExplainActions makes one call): the working of
---every figure of the flow, said for every item whether a surface shows it or not.
---`flow`, the wait and NOW:
---  fair the price it is read against; w1 the front's wait and proven the rate (the first half's);
---  n the line's listings, quiet those of them counted under one, busy the busy line;
---  ahead those ahead of a listing at Fair by traffic, cheaper and tied counted whole; wait W(Fair) in
---  hours and tier its step of the Sells ladder; stood the oldest unsold at or under Fair at a busy
---  trader, "hours,price";
---  clear the clear price and room its room in listings; recent the recent side and recentOf "the sales
---  it is of,recent|newest"; sales the entries read and bargains the goings set aside (amendment 5);
---  now NOW, and conf the confidence read against it (the figure the surfaces show is the `conf` line's).
---`flowdeal`, the deal as a question of flow:
---  limit the deal's limit in hours ("-": none) and soldStack the middle stack its sales were of; rep and
---  low the row's listing and the cheapest judged by flow, "each,stack,resale,wait,leaves,lots,verdict"
---  (verdict: deal, or why not: rate, wait, floor). The Market's deal marks are the `verdict` lines' own.
---`flowspeed`, the price's speed and the diagnostics:
---  speed percent a day ("-": not known), days the days between the sides' middles, step the arrow (0
---  steady, 1 one, 2 two, 3 two in colour; negative falling); recentSide and olderSide "price,sales,hours
---  ago" of each side of the one fold;
---  supply "now,two days ago" the listings at or under 1.1 x Fair; ages "sold n,as a wait,standing n,as a
---  wait" the ages of competitive listings (their median over ln 2, hours; "-" under two); dear the old
---  dear goings. Diagnostics: nothing reads them.
---@param lines string[] the account's lines: the flow's are added
---@param key string the item's key
---@param itemText string
---@param given table|nil Finder.Flow's, with `rep` and `low` { each, stack, trader } and `guildSales`
---@return integer added how many lines
function Finder.FlowLines(lines, key, itemText, given)
    local Num, Pairs, Line = GSL.ExplainUtils.Num, GSL.ExplainUtils.Pairs, GSL.ExplainUtils.Line
    local flow = Finder.Flow(itemText, given)
    local function Judged(listing)
        if not (listing and listing[1] and flow.fair) then
            return "-"
        end
        local verdict = Finder.FlowDeal(flow, listing[1], listing[2] or 1, listing[3], given and given.guildSales)
        return table.concat({ Num(listing[1]), Num(listing[2] or 1), Num(verdict.resale), Num(verdict.wait), Num(verdict.margin), Num(verdict.lots), verdict.deal and "deal" or (verdict.why or "-") }, ",")
    end
    local function Side(side)
        return side.n > 0 and (Num(side.gold / side.n) .. "," .. Num(side.n) .. "," .. Num(side.age / side.n)) or "-"
    end
    local function AsWait(ages)
        local count = #ages
        if count < 2 then
            return Num(count) .. ",-"
        end
        local middle = count % 2 == 1 and ages[(count + 1) / 2] or (ages[count / 2] + ages[count / 2 + 1]) / 2
        return Num(count) .. "," .. Num(middle / math.log(2))
    end
    local diag = flow.diag
    lines[#lines + 1] = Line(key, "flow", Pairs({ { "fair", Num(flow.fair) }, { "w1", Num(flow.w1) }, { "proven", Num(flow.proven) }, { "n", Num(flow.line.n) }, { "quiet", Num(flow.quiet) }, { "busy", Num(flow.busy) },
        { "ahead", Num(flow.ahead) }, { "cheaper", Num(flow.cheaper) }, { "tied", Num(flow.tied) }, { "wait", Num(flow.wait) }, { "tier", Num(DealsUtils.TierOfWait(flow.wait)) },
        { "stood", flow.stood and (Num(flow.stood[1]) .. "," .. Num(flow.stood[2])) or "-" },
        { "clear", Num(flow.clear) }, { "room", Num(flow.room) }, { "recent", Num(flow.recent) }, { "recentOf", flow.recentHow and (Num(flow.recentN) .. "," .. flow.recentHow) or "-" },
        { "sales", Num(flow.sales.n) }, { "bargains", Num(flow.bargains) }, { "now", Num(flow.now) }, { "conf", Num(flow.confNow) } }))
    lines[#lines + 1] = Line(key, "flowdeal", Pairs({ { "limit", Num(QueryUtils.FlowLimit(GSL.Deals.Rule().minTier)) }, { "soldStack", Num(flow.soldStack) },
        { "rep", Judged(given and given.rep) }, { "low", Judged(given and given.low) } }))
    lines[#lines + 1] = Line(key, "flowspeed", Pairs({ { "speed", Num(flow.speed) }, { "days", Num(flow.speedDays) }, { "step", Num(flow.step) },
        { "recentSide", Side(flow.recentSide) }, { "olderSide", Side(flow.olderSide) },
        { "supply", diag and (Num(diag.supplyNow) .. "," .. Num(diag.supplyThen)) or "-" },
        { "ages", diag and (AsWait(diag.soldAges) .. "," .. AsWait(diag.standAges)) or "-" }, { "dear", Num(diag and diag.dear or nil) } }))
    return 3
end

---The lines of an item's tooltip the Market's index answers: Fair Price, Low Price, TSC Price and Listings, each left
---out where there is no figure (the owner, 2026-12-07 02:40: "I think for an individual item, what we'd want to just see
---is: fair price, low price, TSC price, the number of listings, how often it sells."; no Seen line and no trader: "The
---stuff that pertains to a specific deal, like the most profitable deal, I don't think belongs on a tooltip for an
---individual item."). The index alone is asked (HeldItem): nil where it is not built or does not hold the item.
---@param itemText string Finder.TextOfLink's of the link
---@param itemLink string
---@param stack integer|nil how many the tooltip is of
---@return string[]|nil FinderUtils.ItemWords'
local function TooltipLinesIn(held, itemText, itemLink, stack)
    local item
    held, item = HeldItem(held, itemText)
    if not item then
        GSL.Count("tooltipNotInScans")
        return nil
    end
    GSL.Count("tooltipInScans")
    -- (Gear of several kinds is one item here as in the Market: its listings are every kind's, its price the
    -- tooltip's kind's own level's, PriceAt. Low Price: the item's cheapest listing, `lo` and `loStack`.)
    local each, repStack = RepOf(held, item)
    local fair = PriceAt(held, item, itemText)
    local tsc, tscWide = GSL.Tooltip.TscShown(itemLink)     -- (tscWide: a companion's piece's item-wide figure, said "(mismatch)": gsl-tsc)
    local words = FinderUtils.ItemWords({ count = held.count[item], rep = each, repStack = repStack, lo = held.lo[item], loStack = held.loStack[item] }, {
        now = GetTimeStamp(),
        stack = stack,
        fair = fair,
        tsc = tsc,
        tscAside = (tscWide and GSL.TooltipUtils.MISMATCH) or select(6, FinderUtils.Basis(held.traders[item])),     -- (whether TSC's figure takes no part in the price)
    })
    if not fair then
        table.remove(words, 1)      -- ("Fair Price: not known": no figure, no line)
    end
    return words
end
function Finder.TooltipLines(itemText, itemLink, stack)
    local held = Readable()
    if held and held.isStore then
        local ok, words = pcall(TooltipLinesIn, held, itemText, itemLink, stack)
        if ok then
            return words
        end
        StoreFailed("TooltipLines", words)
        held = nil
    end
    return TooltipLinesIn(held, itemText, itemLink, stack)
end

---A count of everything the add-on holds, for the log (0.31.2): after a scan has settled and as
---the table leaves a trader's screen. Two such lines with the same counts and a higher pool
---between them say the rise is not the add-on's held data (the user, 2026-12-06: "Something is
---definitely not being released"). From counters kept, a count a scan, a reading or an item at
---most; the game is asked nothing.
function Finder.LogHeld()
    -- (The lean pass, 2026-12-07: the Log is fixed on; through 0.37.4 this returned at once with the Log and Debug settings off.)
    local scans, _listings, bytes = Scan.Totals()
    local rows = 0
    for _, entry in ipairs(kept) do
        rows = rows + #entry.rows
    end
    local live = Scan.Live()
    -- (Release (b): the store in the index's place: its groups, those with a record, and the size of its saved strings with
    -- the kept orders; "index 0" while none is held, which on the add-on's own paths is always.)
    local MS = GSL.MarketStore
    local groups, records, storeBytes = 0, 0, 0
    if MS and MS.Saved() then
        groups, records, storeBytes = MS.Held()
    end
    GSL.Log("held: store %d group(s), %d with a record, %.2f MB with its kept orders; index %d item(s), %d deal row(s); %d scan(s), %.2f MB; gone %d record(s); sold figures %d item(s); averages %d link(s); pieces known %d; categories %d; gear names %d; own quality %d; pages seen %d item(s); readings kept %d with %d row(s); live deals %d; table rows %d",
        groups, records, storeBytes / (1024 * 1024), index and index.n or 0, index and index.deals or 0, scans, bytes / (1024 * 1024), GSL.Gone and (GSL.Gone.Totals()) or 0, GSL.Gone and GSL.Gone.FiguresKept() or 0, Deals.AveragesKept(), GSL.Item.Kept(),
        categoriesKept, gearNamesKept, ownQualityKept, GSL.Market and GSL.Market.SeenItems() or 0, #kept, rows, live and #live.listings or 0, GSL.Table and GSL.Table.RowsHeld() or 0)
end

---@return table|nil the index as it stands, for a look at it (tests, the status)
function Finder.IndexHeld()
    return IndexHeld()
end

---Tests only: today's index built from nothing, as the Market's reading built it through 0.54.0 (the guilds' totals read
---first where old, the maintained store told as the building began and ended, a trader's results judged again), the
---reference the store's records are held to (store_golden.lua, index_lean.lua). Release (b) builds it on no path of the
---add-on's own: nothing but a test calls this. A job on the queue: step frames until the queue is empty.
---@return table job
function Finder.BuildIndexForTests(quiet)
    index, pendingUpdate, building = nil, nil, nil
    Query.RefreshStatsIfOld("the market")
    local step = nil
    GSL.Count("indexBuildsForTests")
    local builtBefore = GSL.diagnostics.counters.indexBuilt
    return Query.Enqueue({
        label = "the market's index (tests)",
        Step = function(_job, deadlineMs)
            if not step then
                if GSL.MarketStore and not quiet then
                    GSL.MarketStore.Call("BuildBegan", GSL.MarketStore.BuildBegan)
                end
                building = { signature = IndexSignature(Deals.Rule()) }
                step = IndexBuilder(Deals.Rule(), nil)
                building.step = step
            end
            return step(deadlineMs)
        end,
        Done = function(_job, dropped)
            building = nil
            -- (a test's reference build is no build of the add-on's own: the counter that says none was built stays as it was)
            GSL.diagnostics.counters.indexBuilt = builtBefore
            if not dropped and index and GSL.MarketStore and not quiet then
                GSL.MarketStore.Call("IndexBuilt", GSL.MarketStore.IndexBuilt, index)
            end
            if not dropped and not quiet then
                GSL.SafeCall("DealsJudgeAgain", Deals.JudgeAgain)
            end
        end,
    })
end

---Tests: the index in hand set (nil: none), with no building or putting right under way.
---@param held table|nil
function Finder.SetIndexForTests(held)
    index, pendingUpdate, building = held, nil, nil
end

---What tells one building of the index from another: a reading's rows name their items by their
---place in the index it was read off (row.index), which means nothing in another building. It is
---a reading's summary.token. (A thing of its own and not the index: what keeps it keeps no index.)
---@return table|nil nil where no index stands, or it is being put right
function Finder.IndexToken()
    local held = IndexHeld()
    if held then
        return not held.updating and held.token or nil
    end
    -- Release (b): the store's numbering (MarketStore.Token: a renumbering or another store makes another).
    local MS = GSL.MarketStore
    return MS and MS.Readable() and MS.Token() or nil
end

---A listing row's item text: its scan's own entry for it (RowOf's `item` is its place there).
---@param row table RowOf's
---@return string
local function TextOfRowOf(row)
    local record = Scan.Record(row.trader)
    return record and Scan.ItemsOf(record)[row.item] or StoreUtils.ItemText(row.key, row.quality, row.name)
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
    -- View Listings found none of them from such a row.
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
                    -- Every scan in the packed form names its items in the one item list: the set
                    -- is found once for all of them (kept by the list it was found in).
                    local items = Scan.ItemsOf(Scan.Record(traderId))
                    set = allowed[items]
                    if set ~= nil then
                        -- (found for another scan of the one item list)
                    elseif spec.key and spec.gear then
                        set = FinderUtils.ItemsOfGearName(items, spec.gear, RankOf)
                    elseif spec.key and pieceName then
                        -- A set piece as the ledger holds it: a scan keeps it under each trait's own
                        -- key, so its places are found by name, as the listing price finds them.
                        set = {}
                        for _, position in ipairs(GSL.Market.ScanPositions(items, spec.key, pieceName)) do
                            set[position] = true
                        end
                    elseif spec.key then
                        set = FinderUtils.ItemsOfKey(items, spec.key)
                    else
                        set = spec.words and (QueryUtils.MatchingItems(items, spec.words)) or false
                    end
                    allowed[traderId], allowed[items] = set, set
                end
                -- A listing has a sale's form: its expiry where a sale has its time, so "since now" is "still for sale".
                QueryUtils.AddSalesBlock(top, block, traderId, now, rankOf, nil, set or nil, cursor.t0)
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
                        mine[row.trader] = record and Scan.SellerPlace(record, me) or 0
                    end
                    row.own = mine[row.trader] > 0 and row.seller == mine[row.trader] or nil
                end
                local link = StoreUtils.LinkOfKey(spec.key)
                local guild, guildSales, tsc = nil, 0, nil
                if link then
                    guild, guildSales = Query.GuildAverage(link)
                    tsc = GSL.Tooltip.TscPrice(link)
                end
                local went = GSL.Gone and GSL.Gone.Figure(spec.key) or nil
                if spec.gear then
                    -- As the Market's row has it: TSC's lowest average for any kind of the gear
                    -- of the level asked for (spec.key's). The listings of that level are set
                    -- against it; those of another level each against their own level's figure
                    -- as the index has it, and against none where it has none.
                    local held = Readable()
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
                    -- (2026-12-06, part C: every level, the view's own among them, set against its one
                    -- price, Finder.ItemPrice: the index's where it is in hand, else one item's read.
                    -- Through part B the view's own level went by its averages and the others by
                    -- PriceAt alone, with no figure where no index was in hand.)
                    local judged = FinderUtils.JudgeListed(same, tsc, guild, guildSales, KEEP_SHARE, Deals.Rule(), went, #same > 0 and Finder.ItemPrice(TextOfRowOf(same[1])) or {})
                    for rank, group in pairs(others) do
                        -- (A level priced by one to four listings and no average marks nothing: JudgeListed with its one price.)
                        local other = FinderUtils.JudgeListed(group, nil, nil, guildSales, KEEP_SHARE, Deals.Rule(), nil, Finder.ItemPrice(TextOfRowOf(group[1])))
                        judged.deals = judged.deals + other.deals
                        if other.lo and (not judged.lo or other.lo < judged.lo) then
                            judged.lo = other.lo
                        end
                    end
                    judged.traders, judged.rank, judged.median = count, own, judged.median or judged.lo
                    summary.item = judged
                else
                    -- (2026-12-06, part C: against the one price of the item, Finder.ItemPrice. Rows of
                    -- another text of the key (another quality) are another item of the index's: each
                    -- set against its own, and the view's figure is that of its cheapest listing's.)
                    local byText, order = {}, {}
                    for _, row in ipairs(rows) do
                        local text = TextOfRowOf(row)
                        if not byText[text] then
                            byText[text], order[#order + 1] = {}, text
                        end
                        table.insert(byText[text], row)
                    end
                    local whole = nil
                    for _, text in ipairs(order) do
                        local part = FinderUtils.JudgeListed(byText[text], tsc, guild, guildSales, KEEP_SHARE, Deals.Rule(), went, Finder.ItemPrice(text))
                        if not whole then
                            whole = part
                        else
                            whole.deals = whole.deals + part.deals
                            if part.lo and (not whole.lo or part.lo < whole.lo) then
                                whole.lo = part.lo
                            end
                        end
                    end
                    if whole then
                        local seenTraders, count = {}, 0
                        for _, row in ipairs(rows) do
                            if not seenTraders[row.trader] then
                                seenTraders[row.trader], count = true, count + 1
                            end
                        end
                        whole.traders = count
                    end
                    summary.item = whole or FinderUtils.JudgeListed(rows, tsc, guild, guildSales, KEEP_SHARE, Deals.Rule(), went, {})
                end
            end
            if summary.item then
                -- The one lowest price of the view with when it was seen: its trader's scan (2026-12-06, part C).
                local cheapest = nil
                for _, row in ipairs(rows) do
                    if not row.own and (not cheapest or row.price / math.max(1, row.stack) < cheapest.price / math.max(1, cheapest.stack)) then
                        cheapest = row
                    end
                end
                local record = cheapest and Scan.Record(cheapest.trader) or nil
                summary.item.loSeen = record and record.at or nil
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
                    current, items, byPosition = traderId, Scan.ItemsOf(Scan.Record(traderId)), {}
                end
                if pass == 1 then
                    over = over + FinderUtils.MarkMarket(byText, rows, block, items, now, spec.lo, spec.hi, FinderUtils.MAX_MARKET_ITEMS, cursor.t0)
                else
                    listings = listings + FinderUtils.AddMarketBlock(byText, byPosition, block, items, traderId, now, cursor.t0)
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
        -- (lines: the place a line of its own in these words, 0.32.0; name: what the traders are ordered by.)
        traders[#traders + 1] = { name = Finder.TraderLabel(traderId), lines = Finder.TraderPlace(traderId), count = at.count, units = at.units, lo = at.lo }
    end
    table.sort(traders, function(a, b)
        if a.lo ~= b.lo then
            return a.lo < b.lo
        end
        return a.name < b.name
    end)
    local link = StoreUtils.LinkOfKey(row.key)
    local tsc, tscWide = nil, nil
    if link then
        tsc, tscWide = GSL.Tooltip.TscShown(link)     -- (tscWide: a companion's piece's item-wide figure, said "(mismatch)": gsl-tsc)
    end
    return FinderUtils.MarketDetails(row, {
        traders = traders,
        scans = (Finder.Summary(nil)),
        tsc = tsc,     -- (the figure TSC's own tooltip leads with, 2026-12-06, part H; Tooltip.TscPrice through part G)
        -- (and whether it takes no part: sales-first part 2; release (b): off the store's view, as the tooltip reads it)
        tscAside = (tscWide and GSL.TooltipUtils.MISMATCH) or TscAsideAt(row.index, Readable()),
        salesLines = (not bare) and link and { GSL.Tooltip.SellsLine(link) } or nil,     -- (one line, how often it sells: 2026-12-06, part D)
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
    local sellerName = row.sellerName or (record and Scan.SellerName(record, row.seller)) or nil
    -- (flowmkt, 2026-12-07, the values audit's V1: the margins against TSC's, the guilds' and the sold average are
    -- no longer handed over: the words say the row's own profit, FinderUtils.Details.)
    local _margin, _marginTsc, _marginGuild, _tsc, guild, guildSales = Judge(row)
    local link = StoreUtils.LinkOfKey(row.key)
    local tsc, tscWide = nil, nil
    if link then
        tsc, tscWide = GSL.Tooltip.TscShown(link)     -- (tscWide: a companion's piece's item-wide figure, said "(mismatch)": gsl-tsc)
    end
    return FinderUtils.Details(row, {
        traderName = Finder.TraderName(row.trader),
        traderWhere = Finder.TraderWhere(row.trader),
        scannedAt = row.seenAt or (record and record.at) or now,
        sellerName = sellerName,
        mine = sellerName ~= nil and sellerName == GetDisplayName(),
        fair = link and GSL.Tooltip.FairInHand(link) or nil,     -- (the index's alone: the words are drawn as the cursor moves)
        -- (The line's figure is the one TSC's own tooltip leads with, 2026-12-06, part H; through part G
        -- the judging's own, `tsc` above, which the margin "Resell at TSC avg" is still worked out by.)
        tsc = tsc,
        -- (And whether it takes no part, sales-first part 2: the listing's item as the index holds it.)
        tscAside = (tscWide and GSL.TooltipUtils.MISMATCH) or TscAsideOfListing(record, row),     -- (release (b): the store's view, as every reader reads it)
        guild = guild,
        guildSales = guildSales,
        salesLines = (not bare) and link and { GSL.Tooltip.SellsLine(link) } or nil,     -- (one line, how often it sells: 2026-12-06, part D)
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
    local places = {}       -- the keys' places in the one item list, as a packed record begins with them
    local keyOf = GSL.GoneUtils.KeyCache()
    -- Gear of one name: every kind the index has met of it (a walk over the index's items, in
    -- the job's first step and not in the button's press).
    local function GearKeys()
        local held = Readable()
        local item = held and target.gear and held.byName[target.gear] or nil
        if item and held.kinds[item] then
            if held.isStore then
                -- (the store's view is no table of texts: the group's places, found in its place map)
                for _, itemText in ipairs(GSL.MarketStore.TextsOfGroup(item)) do
                    keys[string.match(itemText, "^[^;]*")] = true
                end
            else
                for itemText, of in pairs(held.byText) do
                    if of == item then
                        keys[string.match(itemText, "^[^;]*")] = true
                    end
                end
            end
        end
        for key in pairs(keys) do
            local itemId = StoreUtils.ItemNumbers(key)
            for _, place in ipairs(itemId and GSL.Store.PlacesOfKey(key, itemId) or {}) do
                places[#places + 1] = GSL.GoneUtils.PlaceDigits(place)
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
                -- Both forms: a trader's earlier records in today's form, then its packed ones.
                local blocks, packed = {}, {}
                for block, blockKeys in GSL.GoneUtils.EachBlock(record, keyOf) do
                    blocks[#blocks + 1], packed[#blocks + 1] = block, blockKeys or false
                end
                while blockAt <= #blocks do
                    -- Only a block that holds the item is taken apart (GoneUtils.Holds): the
                    -- others would be 13.7 MB of garbage a pass at a full store, with the pool
                    -- at a trader a few MB under its limit.
                    local block, blockKeys = blocks[blockAt], packed[blockAt] or nil
                    if GSL.GoneUtils.Holds(block, keys, blockKeys and places or nil) then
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
                        end, blockKeys)
                    end
                    blockAt = blockAt + 1
                    if GetGameTimeMilliseconds() >= deadlineMs then
                        return false
                    end
                end
                at, blockAt = at + 1, 1
            end
            -- Then its lines (what went older than 3 days, or beyond its newest 100), each labelled with its span.
            local now, lineRows = GetTimeStamp(), 0
            GSL.Gone.EachLine(function(key, goings, sales, middle, from, to, span)
                if keys[key] and to >= since then
                    lineRows = lineRows + 1
                    rows[#rows + 1] = { false, sales, math.floor(middle * sales + 0.5), math.min(to, now), 0, nil, gone = GSL.GoneUtils.Kind(false, false), key = key, quality = target.quality,
                        name = target.name, line = span, from = from, to = to, goings = goings, sales = sales, middle = middle, traderName = GSL.QueryUtils.SpanWords(from, to, now) }
                end
            end, keyOf)
            read = read + lineRows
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
    -- (Gone's figures of every item may be others: every record of the maintained Market store is marked.)
    if GSL.MarketStore then
        GSL.MarketStore.Call("MarkAll", GSL.MarketStore.MarkAll, "the listings gone between scans changed: " .. tostring(why))
    end
    if index or building then
        GSL.Log("finder: the index let go: the listings gone between scans changed (%s)", tostring(why))
        DropIndex()
    end
end

---@param keepSaved boolean|nil true: as a UI load does, the game's saved answers stay (AnswersActions); else they are forgotten too (tests: nothing is known of any item)
function Finder.Reset(keepSaved)
    if keepSaved then
        Answers.Reset()
    else
        Answers.Forget()
    end
    levelRanks = {}
    categoryOf, categoriesKept, byItemType, byFilterType = {}, 0, nil, nil
    ownQuality, ownQualityKept, ownSeeded = {}, 0, false
    askedToJudge, askedToJudgeKept = {}, 0
    gearNames, gearNamesKept, gearNamesUnasked = {}, 0, {}
    kept, index, building, pendingUpdate, collectDue = {}, nil, nil, nil, false
    readKept = nil
    firstReading = nil
    -- (tests: what the Market reads is made anew from the scans at the next reading, as the index was built anew through
    -- step 6; the store is derived data)
    local MS = GSL.MarketStore
    if MS and MS.Saved() then
        MS.Release()
        GSL.Store.SetMarketStore(nil)
        MS.Begin()
    end
end

-- What the maintained Market store (MarketStoreActions) works with: today's builder in its putting-right mode over a
-- scratch of the store's own (its round), the rule of what one item is (a gear name and its kinds), the index's signature,
-- and whether TSC's table is still being read.
Finder.Builder, Finder.GearKeyOf, Finder.GearVerdict, Finder.PieceNames, Finder.IndexSignature, Finder.TscLoading =
    IndexBuilder, GearKeyOf, GearVerdict, PieceNames, IndexSignature, TscLoading
-- And what a reading of the Market asks of an item and shows of it, for the store's kept orders and their walk
-- (MarketOrdersActions; release (b)).
Finder.Readable = Readable
Finder.TradeValue, Finder.TradeAsk, Finder.TradeRow, Finder.RepOf, Finder.DealOf, Finder.SeenOf =
    TRADE_VALUE, TradeAsk, TradeRow, RepOf, DealOf, SeenOf

GSL.Finder = Finder

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("FinderActions")
end
