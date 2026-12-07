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
--
-- From the storage rework every going is written in the packed form (GoneUtils.Encode: the item by
-- its place in the one item list, 18 bytes), and a trader's record carries v = 2. A record saved
-- before (today's form) is read as it is; where such a trader takes a new going, its earlier
-- records are kept beside the new ones as `old` until the conversion writes them again
-- (ConvertActions' stage of the gone listings).
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local Store = GSL.Store
local GoneUtils = GSL.GoneUtils

local Gone = {}

-- What the listings that probably sold went for, by item key (GoneUtils.EndFigures): worked out
-- by whoever reads every record anyway (the Market's index does at each building and putting
-- right, and hands them in), else here, a few blocks a frame (ReadFigures). Records a scan or a
-- search adds do not have them worked out again at once: a figure half an hour old is as good.
-- (Declared above everything that touches them: in 0.31.0 as first written they stood below
-- Gone.Compare and Gone.Went, which then wrote globals, and the figures never went stale. Found
-- in review, 2026-12-06.)
local figures, figuresAt, figuresStale = nil, 0, false
local FIGURES_REST_S = 1800
local reading = nil             -- the reading under way: { gathering, blocks, at, read, startedMs }
local BLOCKS_A_STEP = 10        -- of at most StoreUtils.BLOCK_LIMIT bytes each: some hundreds of records a frame

---@return table<integer, table> this megaserver's records, by the trader's guild id
local function Traders()
    return Store.Gone().traders
end

local HOUR_S = 3600
local generation = 0     -- bumped at every change of the records: what was worked out of them (Gone.Names) is of an earlier one

---@param guildId integer
---@param name string|nil the guild's name
---@return table the trader's record in the packed form, made where there is none
local function RecordOf(guildId, name)
    local traders = Traders()
    local record = traders[guildId]
    if not GoneUtils.Valid(record) then
        record = GoneUtils.NewRecord(name)
        record.v = 2
        traders[guildId] = record
    elseif record.v ~= 2 then
        -- Kept in today's form: its records stay as they are, beside the new ones, until converted.
        record.old = { blocks = record.blocks, bn = record.bn, bo = record.bo, n = record.n or 0 }
        record.blocks, record.bn, record.bo, record.n, record.v = {}, {}, {}, 0, 2
    end
    if name and name ~= "" then
        record.name = name
    end
    return record
end

---The place of an item's text in the one item list, made there where it is new.
---@param text string
---@return integer|nil
local function PlaceOfText(text)
    local itemId = StoreUtils.ItemNumbers(text)
    return itemId and Store.Place(text, itemId) or nil
end

---The place of an item named by its key alone (a purchase, a search): the first place of the one
---item list holding that key, else one made for it, named by the key (no quality, no name: an item
---no scan holds any longer keeps its entry this way, and no reader asks it more than its key).
---@param key string
---@return integer|nil
local function PlaceOfKey(key)
    local itemId = StoreUtils.ItemNumbers(tostring(key or ""))
    if not itemId then
        return nil
    end
    return Store.PlaceOfKey(key, itemId) or Store.Place(StoreUtils.ItemText(key, 0, ""), itemId)
end
Gone.PlaceOfKey = PlaceOfKey

---Keep records in the trader's packed blocks.
---@param record table
---@param records string[]
---@param times integer[]
local function Write(record, records, times)
    StoreUtils.Pack(record.blocks, record.bn, record.bo, records, times)
    record.n = (record.n or 0) + #records
    generation = generation + 1
end

---One going in the packed form, or a log line where it is refused.
---@return boolean kept
local function WriteOne(guildId, name, key, stack, price, at, kind, windowHours, leftHours)
    local place = PlaceOfKey(key)
    local text, said = GoneUtils.Encode(place or 0, stack, price, at, kind, windowHours, leftHours)
    if said then
        GSL.Log("gone %s (%d): %s of %s past what the packed form holds: %s", tostring(name), guildId, said, tostring(key), text and "kept at the limit" or "the record is refused")
    end
    if not text then
        return false
    end
    Write(RecordOf(guildId, name), { text }, { at })
    return true
end

-- DIAGNOSTIC (own-check; gsl-demand part 2, 2026-12-07): to remove once it has answered.
-- At a trader of one of the player's own guilds both are known: what a rescan saw go, and what the guild's
-- history says sold. One line a rescan there sets the two side by side, so the snapshot method is measured
-- against the truth where there is one (the owner, 2026-12-07 about 03:40: "We want to do the best at gathering
-- as much accurate data as we can ... We don't want to rely too much on the guilds that I happen to be a part
-- of ... unless we get the snapshot inference correct."):
--   own check <guild> (<id>): window W h; gone with time left G: likely a (a' matched to a sale), cheaper stayed b
--   (b'), put up anew c (c'); the guild's sales in the window S: M seen gone, U not seen (put up and sold between
--   the two scans); the scan before it whole|stopped early; the guild's newest sale kept N h before this scan
-- (The last two say how far the line can be trusted, found in review, 2026-12-07: after a scan that stopped
-- early a sale of a listing on a page not read counts as not seen; and where the guild's history was not read
-- up to this scan, N large, S is short. A later reader leaves such lines out.)
-- A going is matched to a sale of the same item id, stack and price made between the two scans, each sale once.
-- What the lines of many rescans let a later build set, as constants in the code for every player (never a
-- factor a player's own guilds supply): a' / a, how much of a likely going is a sale; b' / b and c' / c, whether
-- a going with a cheaper one left or put up anew should count for a part; and S / M by W, how many sales stand
-- behind each one the scans see, by the window's length (the sales put up and sold between two scans are the
-- ones a scan never sees). Behind the Log setting: with it off the sales are not read. It keeps nothing.
-- (An item past its newest 100 single sales has the rest in lines a day, which are not read: S is then short.)
local function OwnCheck(guildId, name, result, oldAt)
    local guild = Store.Record(guildId)
    -- (gsl-close, 2026-12-07: Log is fixed on, GSL.Fixed.log; the saved Log and Detail log keys through 0.40.0.)
    if not GSL.Fixed.log or type(guild) ~= "table" or type(guild.blocks) ~= "table" or result.v ~= 2 then
        return
    end
    local from, to = oldAt, result.at
    -- The guild's sales in the window, counted by item id, stack and price.
    local sales, sold, idOfItem = {}, 0, {}
    local newest = 0
    for index = 1, #guild.blocks do
        newest = math.max(newest, guild.bn and guild.bn[index] or 0)
    end
    for index, block in ipairs(guild.blocks) do
        if (not guild.bn or (guild.bn[index] or to) >= from) and (not guild.bo or (guild.bo[index] or from) <= to) then
            StoreUtils.EachSale(block, function(item, quantity, price, time)
                if time >= from and time <= to and quantity > 0 then
                    local itemId = idOfItem[item]
                    if itemId == nil then
                        local key = Store.Item(item)
                        itemId = key and StoreUtils.ItemNumbers(key) or false
                        idOfItem[item] = itemId
                    end
                    if itemId then
                        local sale = itemId .. ":" .. quantity .. ":" .. price
                        sales[sale], sold = (sales[sale] or 0) + 1, sold + 1
                    end
                end
            end)
        end
    end
    -- The goings, by what was seen of each, and those a sale answers.
    local dict, idOfPlace = Store.Dict(), {}
    local went, matched = { 0, 0, 0 }, { 0, 0, 0 }
    GoneUtils.EachPacked(table.concat(result.records), function(place, stack, price, _goneAt, kind)
        local _bought, cheaperStayed, reposted = GoneUtils.ReadKind(kind)
        local which = reposted and 3 or cheaperStayed and 2 or 1
        went[which] = went[which] + 1
        local itemId = idOfPlace[place]
        if itemId == nil then
            local key = type(dict[place]) == "string" and StoreUtils.KeyOfItem(dict[place]) or nil
            itemId = key and StoreUtils.ItemNumbers(key) or false
            idOfPlace[place] = itemId
        end
        local sale = itemId and (itemId .. ":" .. stack .. ":" .. price) or nil
        if sale and (sales[sale] or 0) > 0 then
            sales[sale], matched[which] = sales[sale] - 1, matched[which] + 1
        end
    end)
    local seen = matched[1] + matched[2] + matched[3]
    GSL.Log("own check %s (%d): window %d h; gone with time left %d: likely %d (%d matched to a sale), cheaper stayed %d (%d), put up anew %d (%d); the guild's sales in the window %d: %d seen gone, %d not seen (put up and sold between the two scans); the scan before it %s; the guild's newest sale kept %s before this scan",
        tostring(name), guildId, result.windowHours, went[1] + went[2] + went[3], went[1], matched[1], went[2], matched[2], went[3], matched[3], sold, seen, sold - seen,
        result.oldPartial and "stopped early" or "whole", newest > 0 and GSL.Fmt("%d h", math.max(0, math.floor((to - newest) / 3600))) or "none")
end

-- DIAGNOSTIC (share check; gsl-flowbuild, 2026-12-07; the flow design's build plan, part 2): to remove once it has answered.
-- What a listing at a quiet trader counts for among those ahead of a new one (QueryUtils.FLOW.QUIET_K) rests on 3
-- sales of the owner's log. The router, 2026-12-07: "The quiet share (it rests on 3 sales) is built as amendment 10
-- says ... the share-check diagnostic line of the design's build plan part 2 is built so weeks of exports can correct
-- it". So every rescan of another guild's trader says what its competitive listings did over the window:
--   share check <guild> (<id>): traffic T a day, S of the busy line B (a listing here counts C); window W h; at or
--   under its item's Fair Price: N listing(s) stood at the scan before, L of them went and count as sold
-- L / (N x W) by S, over many rescans, is how fast a listing sells at a trader of that traffic: the curve
-- QueryUtils.FlowShare stands in for, to be set as a constant for every player. A listing is set against its item's
-- Fair Price as the Market's index in hand has it (Finder.PriceAt: nothing asked of the game); with no index in hand
-- nothing is said. Behind the Log setting: with it off nothing is read. It keeps nothing.
local function ShareCheck(guildId, name, old, result)
    local Finder = GSL.Finder
    if not GSL.Fixed.log or result.v ~= 2 or not (Finder and Finder.PriceAt and Finder.IndexHeld and Finder.IndexHeld()) then
        return
    end
    local items, fairOf, stood = GSL.ScanUtils.ItemsOf(old), {}, 0
    local function Stood(item, stack, price)
        local fair = fairOf[item]
        if fair == nil then
            fair = items[item] and Finder.PriceAt(items[item]) or false
            fairOf[item] = fair
        end
        if fair and stack > 0 and price / stack <= fair then
            stood = stood + 1
        end
    end
    for _, block in ipairs(old.blocks) do
        StoreUtils.EachSale(block, Stood, old.v == 2 and old.t0 or nil)
    end
    local dict, fairOfPlace, sold = Store.Dict(), {}, 0
    GoneUtils.EachPacked(table.concat(result.records), function(place, stack, price, _goneAt, kind)
        if stack > 0 and GoneUtils.LikelySale(kind) then
            local fair = fairOfPlace[place]
            if fair == nil then
                fair = type(dict[place]) == "string" and Finder.PriceAt(dict[place]) or false
                fairOfPlace[place] = fair
            end
            if fair and price / stack <= fair then
                sold = sold + 1
            end
        end
    end)
    local traffic, busy = Gone.Traffic(guildId), Gone.Demand().busy
    GSL.Log("share check %s (%d): traffic %s a day, %s of the busy line %s (a listing here counts %.2f); window %d h; at or under its item's Fair Price: %d listing(s) stood at the scan before, %d of them went and count as sold",
        tostring(name), guildId, traffic and string.format("%.1f", traffic) or "not known", (traffic and busy and busy > 0) and string.format("%.2f", traffic / busy) or "no share",
        busy and string.format("%.1f", busy) or "(none)", GSL.QueryUtils.FlowShare(traffic, busy), result.windowHours, stood, sold)
end

---A whole scan of a store has taken the place of an earlier one: keep what it no longer holds.
---@param guildId integer
---@param old GuildSalesLedgerTrader the earlier scan
---@param new GuildSalesLedgerTrader the scan just ended
---@return table|nil comparison GoneUtils.Compare's result; nil where the two could not be compared
function Gone.Compare(guildId, old, new)
    local startedMs = GetGameTimeMilliseconds()
    local result = GoneUtils.Compare(old, new, PlaceOfText)
    if not result then
        GSL.Log("gone %s (%d): not compared (the scan before it is no earlier, or this one is not whole)", tostring(new.name), guildId)
        return nil
    end
    if result.said then
        GSL.Log("gone %s (%d): %d going(s) past what the packed form holds: %s kept at the limit, %d refused", tostring(new.name), guildId, result.went, result.said, result.refused)
    end
    local record = RecordOf(guildId, new.name)
    Write(record, result.records, result.times)
    record.cmp[#record.cmp + 1] = GoneUtils.ComparisonText(result)
    Gone.DemandStale()
    -- DIAGNOSTIC (own-check): a rescan of an own guild's trader, set beside that guild's sales. To remove once it has answered.
    if Gone.OwnGuilds()[guildId] then
        GSL.SafeCall("own check", OwnCheck, guildId, record.name, result, old.at)
    else
        -- DIAGNOSTIC (share check): a rescan of another guild's trader, its competitive listings against its traffic. To remove once it has answered.
        GSL.SafeCall("share check", ShareCheck, guildId, record.name, old, result)
    end
    -- A scan's worth of goings. The index's putting right reads every record in a moment and
    -- hands the figures in; where no index is held they are worked out anew when next asked
    -- for after a rest.
    if figures then
        figuresStale, figuresAt = true, GetTimeStamp()
    end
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
    WriteOne(guildId, name, key, stack, price, now, GoneUtils.KIND_BOUGHT, 0, math.max(0, math.floor((leftSeconds or 0) / 3600)))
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
    local BY_SEARCH = true
    WriteOne(guildId, name, key, stack, price, now, GoneUtils.Kind(cheaperStayed, reposted, BY_SEARCH), math.max(0, math.floor((windowSeconds or 0) / 3600)),
        math.max(0, math.floor((leftSeconds or 0) / 3600)))
    figuresStale = true
end

---@param worked table<string, number>|nil GoneUtils.EndFigures'; nil: none are held
function Gone.SetFigures(worked)
    figures, figuresAt, figuresStale = worked, GetTimeStamp(), false
    reading = nil       -- handed in whole: a reading under way is of nothing newer
end

---@return boolean figures are held and no listing was written gone, nor a record changed, since they were set
---(Finder's putting right then leaves them as they are: p4-garbage, 2026-12-06)
function Gone.FiguresFresh()
    return figures ~= nil and not figuresStale
end

---@return integer the items with a sold figure held (Finder.LogHeld): a count an item, some hundreds
function Gone.FiguresKept()
    local count = 0
    for _ in pairs(figures or {}) do
        count = count + 1
    end
    return count
end

---@return table<integer, boolean> the player's own guilds: their traders' listings are sales the game tells of itself
local function OwnGuilds()
    local own = {}
    for _, guildId in ipairs(Store.GuildIds()) do
        own[guildId] = true
    end
    return own
end
Gone.OwnGuilds = OwnGuilds

-- What the comparisons kept say of every trader (GoneUtils.Demand): how long each was watched and how
-- much sold there. Per trader, in memory only: a table of five numbers each, worked out from the comparisons when
-- one is written, and again after DEMAND_KEPT_S (a watched hour's weight moves with the clock). Nothing
-- of it is saved, and nothing is kept by item.
local DEMAND_KEPT_S = 300
local demand, demandAt = nil, 0

---The figures are to be worked out anew when next asked for (a comparison was written, the records were replaced).
function Gone.DemandStale()
    demand = nil
end

---@return table GoneUtils.Demand's, of now: { traders = { [guildId] = { x3, x28, traffic, est, windows } }, others, busy, watched, recent, own, meanX28 }
function Gone.Demand()
    local now = GetTimeStamp()
    if not demand or now - demandAt > DEMAND_KEPT_S or now < demandAt then
        demand, demandAt = GoneUtils.Demand(Traders(), OwnGuilds(), now), now
        GSL.QueryUtils.RateSet(demand)
    end
    return demand
end
-- (DealsUtils.Tier asks through here, so a word is never read against figures of a comparison ago.)
GSL.QueryUtils.RATE.refresh = Gone.Demand

---A guild's traffic (gsl-demand part 3, 2026-12-07): THE one function that answers it, for every surface and
---for a later part (the owner asked for the deal test to weigh the traffic of where the other listings stand).
---The owner, 2026-12-07 about 03:30: "Ultimately, we want to determine which cities have the highest amount of
---traffic." Kept by guild, never by city: traders change place every week, and where a guild stands now is
---GSL.Place.Of's to say. Read from the scans alone, the player's own guilds' traders like any other (the owner,
---about 03:40: "We don't want to rely too much on the guilds that I happen to be a part of").
---@param guildId integer
---@return number|nil perDay the listings that went from its trader and count as sold, a day, over the time it was watched (never less than 12 hours of it, the newest weighing most); nil: not rescanned in four weeks
---@return boolean est the figure rests in part on comparisons kept before the count (GoneUtils.LIKELY_OF_WENT)
---@return boolean busy it is one of the busiest third of the traders with a figure
---@return integer|nil rank its place among them, the busiest 1
---@return integer|nil of how many they are
function Gone.Traffic(guildId)
    local all = Gone.Demand()
    local one = all.traders[guildId]
    if not one then
        return nil, false, false, nil, nil
    end
    return one.traffic, one.est, all.busy ~= nil and one.traffic >= all.busy, one.rank, #all.ranked
end

---The busiest traders, for Status.
---@param most integer
---@return table[] { guildId, name, perDay, est } the busiest first, `most` of them at most
function Gone.Busiest(most)
    local all, list = Gone.Demand(), {}
    local traders = Traders()
    for index = 1, math.min(most, #all.ranked) do
        local guildId = all.ranked[index]
        local one, record = all.traders[guildId], traders[guildId]
        list[index] = { guildId = guildId, name = type(record) == "table" and record.name or "", perDay = one.traffic, est = one.est }
    end
    return list
end

---What a scan's end says of its comparison: the comparison in words, then the trader's traffic.
---@param guildId integer
---@param comparison table GoneUtils.Compare's or ReadComparison's
---@return string
function Gone.ComparedWords(guildId, comparison)
    local text = GoneUtils.Sentence(comparison)
    local traffic = GoneUtils.TrafficWords(Gone.Traffic(guildId))
    return traffic and (text .. " " .. traffic) or text
end

---Read the records for the figures, BLOCKS_A_STEP blocks now and as many each frame after: with
---the records at their limit a reading in one go was 80 ms and 6 MB of garbage on whatever frame
---asked first, a tooltip's as likely as not (found in review, 2026-12-06). A store of a few
---blocks is read at once. Meanwhile the figures held before are answered with.
local function ReadFigures()
    local now = GetTimeStamp()
    local job = { gathering = GoneUtils.NewFigures(now - GoneUtils.SALE_DAYS * 86400), blocks = {}, keys = {}, at = 1, read = 0, startedMs = GetGameTimeMilliseconds() }
    local own = OwnGuilds()
    local keyOf = GoneUtils.KeyCache()
    for guildId, record in pairs(Traders()) do
        if not own[guildId] and GoneUtils.Valid(record) then
            for block, keys, newest in GoneUtils.EachBlock(record, keyOf) do
                if (newest or 0) >= job.gathering.since then
                    job.blocks[#job.blocks + 1], job.keys[#job.blocks + 1] = block, keys or false
                end
            end
        end
    end
    local function take(each, stack, price, goneAt, kind)
        job.read = job.read + 1
        GoneUtils.AddFigure(job.gathering, each, stack, price, goneAt, kind)
    end
    local step
    local function Step()
        if reading ~= job then
            return      -- figures were handed in, or records dropped, since: this reading is let go
        end
        for _ = 1, BLOCKS_A_STEP do
            local block = job.blocks[job.at]
            if not block then
                -- And the lines (a few, of other guilds' stores only): each as its middle as often as it had likely sales.
                Gone.EachLine(function(key, _goings, sales, middle, from, to)
                    GoneUtils.AddLineFigure(job.gathering, key, sales, middle, GoneUtils.LineTime(from, to, now))
                end, keyOf)
                Gone.SetFigures(GoneUtils.EndFigures(job.gathering))
                local count = 0
                for _ in pairs(figures) do
                    count = count + 1
                end
                GSL.Count("goneFiguresRead")
                GSL.Log("gone: what the listings that probably sold went for: %d item(s) with %d or more of them in %d day(s), of %d record(s) read in %d block(s); %d ms from first to last", count,
                    GoneUtils.MIN_SALES, GoneUtils.SALE_DAYS, job.read, #job.blocks, GetGameTimeMilliseconds() - job.startedMs)
                return
            end
            job.at = job.at + 1
            GoneUtils.Each(block, take, job.keys[job.at - 1] or nil)
        end
        zo_callLater(step, 0)
    end
    step = GSL.Guard("GoneFigures", Step)
    reading = job
    step()
end

---How many listings of an item that went count as sales (GoneUtils.CountsAsSale), at the traders of
---other guilds than the player's, as the index counts them while it reads the gone records for the
---figures (FinderActions' IndexBuilder): for an item's own read of its confidence (gsl-miss).
---(The merge of 0.33.7 with the storage rework: the single records are read in whichever form a trader's
---are kept, a packed block searched for the key's places; and a folded line of a day or a week counts
---the likely sales it holds, every one, GoneUtils.LineCountsAsSales, as the index's reading counts it.)
---@param key string
---@param now integer
---@return integer
---(2026-12-06, sales-first: with `prices`, each one's price for one is put in it: the median an
---item's price is anchored on takes them, FinderUtils.SalesAnchor.)
---@param prices number[]|nil
function Gone.SoldCount(key, now, prices)
    local own, keys, since, count = OwnGuilds(), { [key] = true }, now - GoneUtils.SALE_DAYS * 86400, 0
    local keyOf, places = GoneUtils.KeysOnly(), {}     -- (the item's own places alone: no key is made for another's)
    local itemId = GSL.StoreUtils.ItemNumbers(key)
    for _, place in ipairs(itemId and Store.PlacesOfKey(key, itemId) or {}) do
        places[#places + 1] = GoneUtils.PlaceDigits(place)
        keyOf[place] = key
    end
    -- (Walked with no iterator made a record, and one function for every block: GoneUtils.EachBlockDo. tip,
    -- 2026-12-07: GoneUtils.EachBlock's table and closure a record were garbage in every item tooltip.)
    local function Take(each, stack, price, goneAt, kind)
        if each == key and GoneUtils.CountsAsSale(since, stack, price, goneAt, kind) then
            count = count + 1
            if prices then
                prices[#prices + 1] = price / stack
            end
        end
    end
    local function Block(block, blockKeys)
        if GoneUtils.Holds(block, keys, blockKeys and places or nil) then
            GoneUtils.Each(block, Take, blockKeys)
        end
    end
    for _, traderId in ipairs(Gone.GuildIds()) do
        GoneUtils.EachBlockDo(not own[traderId] and Gone.Record(traderId) or nil, keyOf, Block)
    end
    Gone.EachLine(function(lineKey, _goings, sales, middle, from, to)
        if lineKey == key then
            local taken = GoneUtils.LineCountsAsSales(since, sales, middle, GoneUtils.LineTime(from, to, now))
            -- (Sales-first: a folded line's likely sales each at its middle price, as the index's gathering
            -- takes them (GoneUtils.AddLineFigure): the median is weighed by the line's count.)
            for _ = 1, prices and taken or 0 do
                prices[#prices + 1] = middle
            end
            count = count + taken
        end
    end, keyOf)
    return count
end

---One item's listings gone that count as sold, one by one, for its flow (gsl-flowbuild, 2026-12-07: NOW's recent
---side and the price's speed; Finder.Flow): the single records of every trader of another guild than the
---player's (as the rate reads them: GoneUtils.LikelySale), and the lines a day they are folded into. Read on
---demand for the one item a card, the listing screen or an account shows; nothing is kept.
---@param key string the item's key
---@param now integer
---@param single fun(each: number, stack: integer, hoursAgo: number, windowHours: number, stoodHours: number) a listing gone: its price for one, when (the middle of its window), its window, and how long it had stood when last seen
---@param line fun(sales: integer, middle: number, hoursAgo: number, span: string) a folded line's likely sales and their middle price
function Gone.FlowSales(key, now, single, line)
    local own, keys = OwnGuilds(), { [key] = true }
    local keyOf, places = GoneUtils.KeysOnly(), {}     -- (the item's own places alone: no key is made for another's)
    local itemId = GSL.StoreUtils.ItemNumbers(key)
    for _, place in ipairs(itemId and Store.PlacesOfKey(key, itemId) or {}) do
        places[#places + 1] = GoneUtils.PlaceDigits(place)
        keyOf[place] = key
    end
    local life = GSL.ListedUtils.DURATION_S / 3600
    local function Take(each, stack, price, goneAt, kind, windowHours, leftHours)
        if each == key and stack > 0 and GoneUtils.LikelySale(kind) then
            windowHours = windowHours or 0
            single(price / stack, stack, math.max(0, (now - goneAt) / 3600) + windowHours / 2, windowHours, life - (leftHours or life))
        end
    end
    local function Block(block, blockKeys)
        if GoneUtils.Holds(block, keys, blockKeys and places or nil) then
            GoneUtils.Each(block, Take, blockKeys)
        end
    end
    for _, traderId in ipairs(Gone.GuildIds()) do
        GoneUtils.EachBlockDo(not own[traderId] and Gone.Record(traderId) or nil, keyOf, Block)
    end
    Gone.EachLine(function(lineKey, _goings, sales, middle, from, to, span)
        if lineKey == key and sales > 0 and middle > 0 then
            line(sales, middle, math.max(0, (now - GoneUtils.LineTime(from, to, now)) / 3600), span)
        end
    end, keyOf)
end

---What the listings of an item that probably sold went for, for one: the middle of them (GoneUtils.Middle).
---@param key string the item's key as its link gives it
---@return number|nil nil where fewer than GoneUtils.MIN_SALES of them are kept, or while the records are first being read
function Gone.Figure(key)
    if not reading and (not figures or (figuresStale and GetTimeStamp() - figuresAt >= FIGURES_REST_S)) then
        ReadFigures()
    end
    return figures and figures[key] or nil
end

---What was worked out from the listings kept as gone (the Market's index: its counts of them, how
---fast its items sell) is of what was kept before: whoever holds such is told. FinderActions
---loads after this file.
---@param why string
local function ToldChanged(why)
    -- The figures held are of records some of which are gone: answered with until they are read
    -- anew, which the next asking begins (no rest: at the records' limit old ones go at every
    -- scan's end, and reading everything in one go each time was the cost found in review).
    reading = nil
    generation = generation + 1
    if figures then
        figuresStale, figuresAt = true, 0
    end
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
            -- Both forms: a trader's earlier records in today's form (`old`), then its own.
            for _, part in ipairs({ record.old or false, record }) do
                for k = part and #part.blocks or 0, 1, -1 do
                    if (part.bn[k] or 0) < cutoff then
                        local count = Gone.CountOf(record, part, part.blocks[k])
                        table.remove(part.blocks, k)
                        table.remove(part.bn, k)
                        table.remove(part.bo, k)
                        part.n = math.max(0, (part.n or 0) - count)
                        dropped = dropped + count
                    end
                end
            end
            if record.old and #record.old.blocks == 0 then
                record.old = nil
            end
        end
    end
    if dropped > 0 then
        ToldChanged("old ones dropped")
    end
    return dropped
end

---@param record table a trader's record
---@param part table the record, or its `old` (today's form)
---@param block string
---@return integer records the block holds
function Gone.CountOf(record, part, block)
    if part == record and record.v == 2 then
        return StoreUtils.CountRecords(block, GoneUtils.SIZE)
    end
    return StoreUtils.CountSales(block)
end

---Keep within GoneUtils.MAX_BYTES, counted in true bytes (GoneUtils.RecordBytes): the oldest
---blocks go, whichever trader's and whichever form.
---@return integer records dropped
function Gone.Fit()
    local traders = Traders()
    local drop = GoneUtils.Overflow(traders, GoneUtils.MAX_BYTES, Gone.Lines and Store.Gone() or nil)
    -- A trader's (or a span's) blocks from the last on, so the numbers of the ones still to go stand.
    table.sort(drop, function(a, b)
        if (a.guildId or 0) ~= (b.guildId or 0) then
            return (a.guildId or 0) < (b.guildId or 0)
        end
        if (a.part or a.span) ~= (b.part or b.span) then
            return (a.part or a.span) < (b.part or b.span)
        end
        if (a.number or 0) ~= (b.number or 0) then
            return (a.number or 0) < (b.number or 0)
        end
        return a.block > b.block
    end)
    local dropped = 0
    for _, entry in ipairs(drop) do
        if entry.span then
            dropped = dropped + Gone.DropLineBlock(entry.span, entry.number, entry.block)
        else
            local record = traders[entry.guildId]
            local part = entry.part == "old" and record.old or record
            local count = Gone.CountOf(record, part, part.blocks[entry.block])
            table.remove(part.blocks, entry.block)
            table.remove(part.bn, entry.block)
            table.remove(part.bo, entry.block)
            part.n = math.max(0, (part.n or 0) - count)
            dropped = dropped + count
            if record.old and #record.old.blocks == 0 then
                record.old = nil
            end
        end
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

---@return integer records kept single
---@return integer bytes what they and the lines take, by the add-on's own count (Lua 5.1's sizes)
---@return integer comparisons kept
---@return integer traders with a record
---@return integer lines the lines a day or a week they were folded into
function Gone.Totals()
    local records, comparisons, traders = 0, 0, 0
    local bytes, lines = GoneUtils.LinesBytes(Gone.Lines())
    for _, record in pairs(Traders()) do
        if GoneUtils.Valid(record) then
            traders = traders + 1
            records = records + (record.n or 0) + (type(record.old) == "table" and (record.old.n or 0) or 0)
            comparisons = comparisons + #record.cmp
            bytes = bytes + GoneUtils.RecordBytes(record)
        end
    end
    return records, bytes, comparisons, traders, lines
end

---Whether a gone listing names a place of the one item list (Store.FreePlace asks before it frees
---one). The places named are gathered once and held until the records change.
local named, namedSignature = nil, nil
---@param place integer
---@return boolean
function Gone.Names(place)
    local signature = generation
    for _, record in pairs(Traders()) do
        if type(record) == "table" and type(record.blocks) == "table" then
            signature = signature * 31 % 1000000007 + #record.blocks + (record.n or 0) * 7 + (record.bn and record.bn[#record.bn] or 0) % 100003
        end
    end
    if Gone.LinesSignature then
        signature = signature * 31 % 1000000007 + Gone.LinesSignature()
    end
    if not named or signature ~= namedSignature then
        named, namedSignature = {}, signature
        for _, record in pairs(Traders()) do
            if GoneUtils.Valid(record) and record.v == 2 then
                for _, block in ipairs(record.blocks) do
                    GoneUtils.EachPacked(block, function(at)
                        named[at] = true
                    end)
                end
            end
        end
        if Gone.MarkLinePlaces then
            Gone.MarkLinePlaces(named)
        end
    end
    return named[place] == true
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

---Forget every record of this megaserver, and the lines they were folded into.
function Gone.Forget()
    local traders = Traders()
    for guildId in pairs(traders) do
        traders[guildId] = nil
    end
    local lines = Gone.Lines()
    lines.days, lines.weeks = {}, {}
    ToldChanged("forgotten")
    figures = nil
    Gone.DemandStale()
end

-- ---------------------------------------------------------------- the lines, and the fold
-- What is single no longer (older than 3 days, or beyond an item's newest 100 over all traders) is
-- folded into a line per item per day, a day's lines past 14 days into a line per item per week,
-- and a week's lines past 90 days are dropped (the user, 2026-12-06 15:44: "if it's older than 3
-- days or there are already 100 listings, we can drop the rest and archive them"). A line holds
-- the goings that count for pace (by the day or week their stretch between the two scans began)
-- and the likely sales with their middle price for one (by when they went). What the player bought
-- himself, what was put up anew and what went at his own guilds' stores is in no line.
-- Kept in world.gone.days[day] and world.gone.weeks[week]: blocks of lines, in the order of their places.
--
-- Each fold works on one bounded unit a call and replaces that unit's blocks whole (a trader's
-- records, a day's lines, a week's), so the daily pass calls them as slices: Gone.FoldDue says
-- what is due, Gone.CapTimes once a pass, then FoldTrader a trader at a time, FoldDay a day at a
-- time, DropWeek a week at a time (Gone.Fold does all of it at once: the checks).

---@return table Store.Gone(), with its days and weeks
function Gone.Lines()
    local gone = Store.Gone()
    if type(gone.days) ~= "table" then
        gone.days = {}
    end
    if type(gone.weeks) ~= "table" then
        gone.weeks = {}
    end
    return gone
end

local FOLD_BLOCKS = 18      -- blocks of single records taken a slice at most: 1,800 records (0.98 MB made at a full gone store; 20 through the lines' 13 bytes, which made 1.008 with a line's 15: the last review of the storage release, N1)

---Where a going's part lands at `now`: its day's line, its week's past 14 days, none past 90.
---@param time number
---@param now integer
---@return string|nil span "days", "weeks"
---@return integer|nil number
local function Route(time, now)
    local day = GoneUtils.Day(time)
    local _, dayEnd = GoneUtils.SpanOf("days", day)
    if dayEnd > now - GoneUtils.DAY_LINE_DAYS * GoneUtils.DAY then
        return "days", day
    end
    local week = GoneUtils.Week(time)
    local _, weekEnd = GoneUtils.SpanOf("weeks", week)
    if weekEnd > now - GoneUtils.KEEP_DAYS * GoneUtils.DAY then
        return "weeks", week
    end
    return nil, nil
end

---Merge into a span's lines and write them again whole (GoneUtils.MergeLines: read by position,
---no table a line).
---@param span string
---@param number integer
---@param adds table<integer, table> place -> { goings, prices = number[] } (one slice's)
---@return integer lines added or made one
local NO_PRICES = {}
local function MergeSpan(span, number, adds)
    local set = Gone.Lines()[span]
    -- (A slice's adds to a span: goings and prices by place, two maps where a table a place and a
    -- list of prices each were made: coder-daily, the slices' garbage at a full gone store.)
    local goingsOf, pricesOf, busyOf = adds.goings, adds.prices, adds.busy or NO_PRICES
    local places = {}
    for place in pairs(goingsOf) do
        places[#places + 1] = place
    end
    for place in pairs(pricesOf) do
        if not goingsOf[place] then
            places[#places + 1] = place
        end
    end
    table.sort(places)
    local parts = {}
    for _, place in ipairs(places) do
        local prices, middle = pricesOf[place] or NO_PRICES, 0
        if #prices >= GoneUtils.MIN_SALES then
            middle = GoneUtils.Middle(prices)
        elseif #prices > 0 then
            for _, price in ipairs(prices) do
                middle = middle + price
            end
            middle = middle / #prices
        end
        local line, said = GoneUtils.EncodeLine(place, goingsOf[place] or 0, #prices, middle, busyOf[place])
        if said then
            GSL.Log("gone lines: %s %d, place %d: %s past what a line holds: %s", span, number, place, said, line and "kept at the limit" or "refused")
        end
        parts[#parts + 1] = line
    end
    local blocks, said = GoneUtils.MergeLines(set[number] or {}, { table.concat(parts) })
    if said then
        GSL.Log("gone lines: %s %d: %s past what a line holds, kept at the limit", span, number, said)
    end
    set[number] = #blocks > 0 and blocks or nil
    generation = generation + 1
    return #places
end

---The time of an item's 100th newest single record over all traders, for the items that have more
---(the rest of theirs is folded however young): once a pass, before the traders' slices.
---@param now integer
---@return table<integer, table> place -> { at, text } the 100th newest: what is older, or as old and after it in text, is beyond
function Gone.CapTimes(now)
    local since = now - GoneUtils.SINGLE_DAYS * GoneUtils.DAY
    local R, EPOCH, SIZE = StoreUtils.ReadDigits, StoreUtils.EPOCH, GoneUtils.SIZE
    local counts, over, any = {}, {}, false
    local function Walk(each)
        for _, record in pairs(Traders()) do
            if GoneUtils.Valid(record) and record.v == 2 then
                for k, block in ipairs(record.blocks) do
                    if (record.bn[k] or 0) >= since then
                        for p = 1, #block - SIZE + 1, SIZE do
                            if EPOCH + R(block, p + 10, 3) * HOUR_S >= since then
                                each(block, p, R(block, p, 3))
                            end
                        end
                    end
                end
            end
        end
    end
    Walk(function(_block, _p, place)
        counts[place] = (counts[place] or 0) + 1
    end)
    for place, count in pairs(counts) do
        if count > GoneUtils.CAP then
            over[place], any = {}, true
        end
    end
    counts = nil
    local caps = {}
    if not any then
        return caps
    end
    Walk(function(block, p, place)
        local list = over[place]
        if list then
            list[#list + 1] = { at = EPOCH + R(block, p + 10, 3) * HOUR_S, text = string.sub(block, p, p + SIZE - 1) }
        end
    end)
    for place, list in pairs(over) do
        table.sort(list, function(a, b)
            if a.at ~= b.at then
                return a.at > b.at
            end
            return a.text < b.text
        end)
        caps[place] = list[GoneUtils.CAP]
    end
    return caps
end

---@return boolean a record of the last 3 days is beyond its item's newest 100 (Gone.CapTimes)
local function Capped(block, p, place, goneAt, caps)
    local cap = caps and caps[place]
    if not cap or goneAt > cap.at then
        return false
    end
    return goneAt < cap.at or string.sub(block, p, p + GoneUtils.SIZE - 1) > cap.text
end

---What is due to be folded at `now`: the days of single records past single (older than 3 days,
---or beyond an item's newest 100), the days of lines past 14 days, the weeks past 90 (each list
---in order: the slices of the daily pass).
---@param now integer
---@param caps table|nil Gone.CapTimes' (made here where nil)
---@return table { singles = { { span, number } } (the line each slice of single records goes to), days = integer[], weeks = integer[] }
function Gone.FoldDue(now, caps)
    caps = caps or Gone.CapTimes(now)
    local due = { singles = {}, days = {}, weeks = {} }
    local cut = now - GoneUtils.SINGLE_DAYS * GoneUtils.DAY
    local R, EPOCH, SIZE = StoreUtils.ReadDigits, StoreUtils.EPOCH, GoneUtils.SIZE
    local groups = {}
    for _, record in pairs(Traders()) do
        if GoneUtils.Valid(record) and record.v == 2 then
            for k, block in ipairs(record.blocks) do
                if (record.bo[k] or 0) < cut or next(caps) then
                    for p = 1, #block - SIZE + 1, SIZE do
                        local goneAt = EPOCH + R(block, p + 10, 3) * HOUR_S
                        if goneAt < cut or Capped(block, p, R(block, p, 3), goneAt, caps) then
                            local span, number = Gone.GroupOf(goneAt, now)
                            groups[span .. number] = groups[span .. number] or { span = span, number = number }
                        end
                    end
                end
            end
        end
    end
    for _, group in pairs(groups) do
        due.singles[#due.singles + 1] = group
    end
    table.sort(due.singles, function(a, b)
        local fa, fb = GoneUtils.SpanOf(a.span, a.number), GoneUtils.SpanOf(b.span, b.number)
        if fa ~= fb then
            return fa < fb
        end
        return a.span < b.span
    end)
    GoneUtils.EachSpan(Gone.Lines(), function(span, number, _blocks, _from, to)
        if span == "days" and to <= now - GoneUtils.DAY_LINE_DAYS * GoneUtils.DAY then
            due.days[#due.days + 1] = number
        elseif span == "weeks" and to <= now - GoneUtils.KEEP_DAYS * GoneUtils.DAY then
            due.weeks[#due.weeks + 1] = number
        end
    end)
    return due
end

---The line a single record's likely sale goes to at `now` (its day's, or its week's past 14 days;
---past 90 days its week, where it is dropped): what a slice of single records is grouped by.
---@param goneAt integer
---@param now integer
---@return string span
---@return integer number
function Gone.GroupOf(goneAt, now)
    local span, number = Route(goneAt, now)
    if not span then
        return "weeks", GoneUtils.Week(goneAt)
    end
    return span, number
end

-- A pass's busy traders, by its caps (the table a pass makes once, Gone.CapTimes; held weakly, so it goes with the pass).
local busyOfCaps = setmetatable({}, { __mode = "k" })

---The traders that count as busy now: the busiest third of the traders rescanned (those with a
---figure of FinderUtils.Traffic, from the comparisons their gone records keep), at least one;
---none where no trader was rescanned.
---@return table<integer, boolean> busy by guild id
function Gone.BusyTraders()
    local FinderUtils = GSL.FinderUtils
    local figures, of = {}, {}
    for guildId, record in pairs(Traders()) do
        local traffic = FinderUtils and GoneUtils.Valid(record) and FinderUtils.Traffic(record.cmp) or nil
        if traffic then
            figures[#figures + 1], of[guildId] = traffic, traffic
        end
    end
    local line = FinderUtils and FinderUtils.BusyLine(figures) or nil
    local busySet = {}
    for guildId, traffic in pairs(of) do
        if line and traffic >= line then
            busySet[guildId] = true
        end
    end
    return busySet
end

---Fold the single records past single whose likely sales go to one line's span (a day, or a week
---past 14 days: Gone.GroupOf), over every trader at once, so the span's likely sales make their
---line's middle together: one slice, out of at most FOLD_BLOCKS blocks. The blocks that held any
---are written again whole with what stays single; each span the slice adds to is written again
---whole. Call again while it says there is more.
---@param group table { span, number } (Gone.FoldDue's singles)
---@param now integer
---@param caps table Gone.CapTimes'
---@return integer folded records taken out of single (into lines, or dropped: past 90 days, bought, put up anew, at an own guild's store)
---@return boolean more records of that group are left past single: call again
function Gone.FoldSingles(group, now, caps)
    local R, EPOCH, SIZE, D = StoreUtils.ReadDigits, StoreUtils.EPOCH, GoneUtils.SIZE, StoreUtils.DECODE
    local cut = now - GoneUtils.SINGLE_DAYS * GoneUtils.DAY
    local from, to = GoneUtils.SpanOf(group.span, group.number)
    local own = OwnGuilds()
    local adds = { days = {}, weeks = {} }
    -- The traders that count as busy as this is folded: the busiest third of those rescanned
    -- (Gone.BusyTraders, reckoned once a pass and kept with its caps). A likely sale at one of
    -- them is counted in its line beside the sales (the line's last two digits): a line is of
    -- every trader together, so this cannot be told of it later.
    local busyTraders = caps and busyOfCaps[caps] or nil
    if not busyTraders then
        busyTraders = Gone.BusyTraders()
        if caps then
            busyOfCaps[caps] = busyTraders
        end
    end
    local function Add(time, place, goings, price, busy)
        local span, number = Route(time, now)
        if not span then
            return
        end
        local byPlace = adds[span][number]
        if not byPlace then
            byPlace = { goings = {}, prices = {}, busy = {} }
            adds[span][number] = byPlace
        end
        if price and busy then
            byPlace.busy[place] = (byPlace.busy[place] or 0) + 1
        end
        if goings > 0 then
            byPlace.goings[place] = (byPlace.goings[place] or 0) + goings
        end
        if price then
            local prices = byPlace.prices[place]
            if not prices then
                prices = {}
                byPlace.prices[place] = prices
            end
            prices[#prices + 1] = price
        end
    end
    local function Due(block, p, goneAt)
        if goneAt < from or goneAt >= to or not (goneAt < cut or Capped(block, p, R(block, p, 3), goneAt, caps)) then
            return false
        end
        local span, number = Gone.GroupOf(goneAt, now)
        return span == group.span and number == group.number
    end
    local ids = {}
    for guildId, record in pairs(Traders()) do
        if GoneUtils.Valid(record) and record.v == 2 then
            ids[#ids + 1] = guildId
        end
    end
    table.sort(ids)
    local folded, touched, more = 0, 0, false
    for _, guildId in ipairs(ids) do
        local record = Traders()[guildId]
        local mine = own[guildId]
        local keepBlocks, keepBn, keepBo, stay = {}, {}, {}, {}
        local foldedHere = 0
        for k, block in ipairs(record.blocks) do
            local hit = false
            if (record.bn[k] or 0) >= from and (record.bo[k] or 0) < to then
                for p = 1, #block - SIZE + 1, SIZE do
                    if Due(block, p, EPOCH + R(block, p + 10, 3) * HOUR_S) then
                        hit = true
                        break
                    end
                end
            end
            if hit and touched >= FOLD_BLOCKS then
                hit, more = false, true
            end
            if hit then
                touched = touched + 1
                local runFrom = nil
                for p = 1, #block - SIZE + 1, SIZE do
                    local goneAt = EPOCH + R(block, p + 10, 3) * HOUR_S
                    if Due(block, p, goneAt) then
                        if runFrom then
                            stay[#stay + 1] = string.sub(block, runFrom, p - 1)
                            runFrom = nil
                        end
                        foldedHere = foldedHere + 1
                        if not mine then
                            local place, kind = R(block, p, 3), D[string.byte(block, p + 13)]
                            local stack, price, windowHours = R(block, p + 3, 2), R(block, p + 5, 5), R(block, p + 14, 2)
                            local bought, _cheaperStayed, reposted = GoneUtils.ReadKind(kind)
                            if not bought and not reposted then
                                Add(goneAt - windowHours * HOUR_S, place, 1, nil)
                            end
                            if GoneUtils.LikelySale(kind) and stack >= 1 and price > 0 then
                                Add(goneAt, place, 0, price / stack, busyTraders[guildId])
                            end
                        end
                    elseif not runFrom then
                        runFrom = p
                    end
                end
                if runFrom then
                    stay[#stay + 1] = string.sub(block, runFrom)
                end
            else
                keepBlocks[#keepBlocks + 1], keepBn[#keepBn + 1], keepBo[#keepBo + 1] = block, record.bn[k], record.bo[k]
            end
        end
        if foldedHere > 0 then
            GoneUtils.PackRun(keepBlocks, keepBn, keepBo, table.concat(stay))
            record.blocks, record.bn, record.bo = keepBlocks, keepBn, keepBo
            record.n = math.max(0, (record.n or 0) - foldedHere)
            folded = folded + foldedHere
        end
    end
    for span, set in pairs(adds) do
        for number, byPlace in pairs(set) do
            MergeSpan(span, number, byPlace)
        end
    end
    if folded > 0 then
        ToldChanged("folded")
    end
    return folded, more
end

---Fold a day's lines past 14 days into its week's (or drop them, the week past 90 days): one slice.
---@param day integer
---@param now integer
---@return integer lines taken out of the day
function Gone.FoldDay(day, now)
    local lines = Gone.Lines()
    local blocks = lines.days[day]
    local from, to = GoneUtils.SpanOf("days", day)
    if not blocks or to > now - GoneUtils.DAY_LINE_DAYS * GoneUtils.DAY then
        return 0
    end
    local span, number = Route(from, now)
    local count = 0
    for _, block in ipairs(blocks) do
        count = count + math.floor(#block / GoneUtils.LINE_SIZE)
    end
    if span == "weeks" then
        local merged, said = GoneUtils.MergeLines(lines.weeks[number] or {}, blocks)
        if said then
            GSL.Log("gone lines: week %d: %s past what a line holds, kept at the limit", number, said)
        end
        lines.weeks[number] = #merged > 0 and merged or nil
    end
    lines.days[day] = nil
    generation = generation + 1
    ToldChanged("folded")
    return count
end

---Drop a week's lines past 90 days: one slice.
---@param week integer
---@param now integer
---@return integer lines dropped
function Gone.DropWeek(week, now)
    local lines = Gone.Lines()
    local blocks = lines.weeks[week]
    local _, to = GoneUtils.SpanOf("weeks", week)
    if not blocks or to > now - GoneUtils.KEEP_DAYS * GoneUtils.DAY then
        return 0
    end
    local count = 0
    for _, block in ipairs(blocks) do
        count = count + math.floor(#block / GoneUtils.LINE_SIZE)
    end
    lines.weeks[week] = nil
    generation = generation + 1
    ToldChanged("old lines dropped")
    return count
end

---Everything due at once, in the daily pass's order (the checks; the pass calls the slices).
---@param now integer
---@return integer records folded
function Gone.Fold(now)
    local caps = Gone.CapTimes(now)
    local due = Gone.FoldDue(now, caps)
    local folded = 0
    for _, group in ipairs(due.singles) do
        local more = true
        while more do
            local count
            count, more = Gone.FoldSingles(group, now, caps)
            folded = folded + count
        end
    end
    -- (What went into a day's line just now may be past 14 days: due anew.)
    due = Gone.FoldDue(now, caps)
    for _, day in ipairs(due.days) do
        Gone.FoldDay(day, now)
    end
    for _, week in ipairs(due.weeks) do
        Gone.DropWeek(week, now)
    end
    return folded
end

---The stretch a span's lines hold at `now`: a day's, less what of it is still single (the last 3
---days); a week's, less the days still a day's lines (the last 14). A line is read at its middle.
---@param span string
---@param number integer
---@param now integer
---@return integer from
---@return integer to
function Gone.LineSpan(span, number, now)
    local from, to = GoneUtils.SpanOf(span, number)
    if span == "days" then
        local single = now - GoneUtils.SINGLE_DAYS * GoneUtils.DAY
        to = math.min(to, from < single and single or now)
    else
        local dayLines = now - GoneUtils.DAY_LINE_DAYS * GoneUtils.DAY
        to = math.min(to, StoreUtils.EPOCH + GoneUtils.Day(dayLines) * GoneUtils.DAY)
    end
    return from, math.max(from + 1, to)
end

---Call `each(key, goings, sales, middle, from, to, span, place)` for every line (the key by GoneUtils.KeyCache).
---@param each function
---@param keyOf table|nil
function Gone.EachLine(each, keyOf)
    keyOf = keyOf or GoneUtils.KeyCache()
    local now = GetTimeStamp()
    GoneUtils.EachSpan(Gone.Lines(), function(span, number, blocks)
        local from, to = Gone.LineSpan(span, number, now)
        for _, block in ipairs(blocks) do
            GoneUtils.EachLine(block, function(place, goings, sales, middle)
                local key = keyOf[place]
                if key then
                    each(key, goings, sales, middle, from, to, span, place)
                end
            end)
        end
    end)
end

---Mark every place a line names (Gone.Names).
---@param named table<integer, boolean>
function Gone.MarkLinePlaces(named)
    GoneUtils.EachSpan(Gone.Lines(), function(_span, _number, blocks)
        for _, block in ipairs(blocks) do
            GoneUtils.EachLine(block, function(place)
                named[place] = true
            end)
        end
    end)
end

---@return integer a number that changes when the lines do (Gone.Names)
function Gone.LinesSignature()
    local signature = 0
    GoneUtils.EachSpan(Gone.Lines(), function(_span, number, blocks)
        signature = (signature * 31 + number + #blocks * 7 + #(blocks[#blocks] or "")) % 1000000007
    end)
    return signature
end

-- CLEANUP PASS (cleanup-pass material, with the drop of master writs saved before 0.34.0 in
-- DailyActions): the records of the places named dropped. Each block that held any is written
-- again in its place with what stays (its newest and oldest by GoneUtils.PackRun, the packer of a
-- run); a span's lines that held any are written again whole (StoreUtils.NewBlockWriter, as the
-- folds write lines); every other block as it was. A trader's records in today's form (`old`) are
-- left: none stands once the conversion has ended, which the daily pass waits for.

---A trader's single gone listings of the places named dropped, its count put right.
---@param guildId integer
---@param places table<integer, any> places of the one item list
---@return integer records dropped
function Gone.DropPlaces(guildId, places)
    local record = Traders()[guildId]
    if not (GoneUtils.Valid(record) and record.v == 2) then
        return 0
    end
    local total = 0
    for k = #record.blocks, 1, -1 do
        local kept, dropped = StoreUtils.WithoutItems(record.blocks[k], GoneUtils.SIZE, places)
        if dropped > 0 then
            total = total + dropped
            if kept == "" then
                table.remove(record.blocks, k)
                table.remove(record.bn, k)
                table.remove(record.bo, k)
            else
                local blocks, bn, bo = {}, {}, {}
                GoneUtils.PackRun(blocks, bn, bo, kept)
                record.blocks[k], record.bn[k], record.bo[k] = blocks[1], bn[1], bo[1]
            end
        end
    end
    if total > 0 then
        record.n = math.max(0, (record.n or 0) - total)
        ToldChanged("master writs saved before 0.34.0 dropped")
    end
    return total
end

---A span's lines of the places named dropped.
---@param span string "days" or "weeks"
---@param number integer
---@param places table<integer, any>
---@return integer lines dropped
function Gone.DropLinePlaces(span, number, places)
    local set = Gone.Lines()[span]
    local blocks = set and set[number]
    if not blocks then
        return 0
    end
    local writer, total = nil, 0
    for index, block in ipairs(blocks) do
        local kept, dropped = StoreUtils.WithoutItems(block, GoneUtils.LINE_SIZE, places)
        if dropped > 0 and not writer then
            writer = StoreUtils.NewBlockWriter(GoneUtils.LINE_SIZE * GoneUtils.LINES_PER_BLOCK)
            for before = 1, index - 1 do
                writer.Put(blocks[before])
            end
        end
        if writer then
            if kept ~= "" then
                writer.Put(kept)
            end
            total = total + dropped
        end
    end
    if writer then
        local written = writer.Blocks()
        set[number] = #written > 0 and written or nil
        ToldChanged("master writs saved before 0.34.0 dropped from the lines")
    end
    return total
end

---Drop one block of a span's lines (Gone.Fit).
---@return integer lines dropped
function Gone.DropLineBlock(span, number, index)
    local set = Gone.Lines()[span]
    local blocks = set and set[number]
    local block = blocks and blocks[index]
    if not block then
        return 0
    end
    table.remove(blocks, index)
    if #blocks == 0 then
        set[number] = nil
    end
    generation = generation + 1
    return math.floor(#block / GoneUtils.LINE_SIZE)
end

-- ---------------------------------------------------------------- the conversion's stage
-- What was saved in today's form is written again in the packed form, a bounded batch a step
-- (ConvertActions runs it, after the scans' stage, on its gate). A step takes the next BATCH_BLOCKS
-- of today's blocks of the lowest trader that has any, writes their records as a fresh writing
-- would (single, whatever their age: folding is the daily pass's), checks what it wrote against
-- what it read, and only then puts them in and takes the old blocks out, in that one step: a save
-- or a crash part-way leaves each trader sound, its records partly in each form, and the next load
-- carries on. A trader whose batch does not check is dropped alone (its records in today's form;
-- what it holds in the packed form and its comparisons stay) and logged.
local BATCH_BLOCKS = 20         -- of today's blocks, some 43 records each: about 860 records a step (under 1 MB made at a full gone store)

---@return table|nil part the trader's records still in today's form: the record itself (not yet marked) or its `old`
local function TodaysPart(record)
    if not GoneUtils.Valid(record) then
        return nil
    end
    if record.v ~= 2 then
        return record
    end
    local old = record.old
    return (type(old) == "table" and type(old.blocks) == "table") and old or nil
end

---@return integer the batches still in today's form, every trader together
function Gone.ConvertLeft()
    local left = 0
    for _, record in pairs(Traders()) do
        local part = TodaysPart(record)
        if part then
            left = left + math.max(1, math.ceil(#part.blocks / BATCH_BLOCKS))
        end
    end
    return left
end

---Convert one batch (the conversion's step).
---@return string|nil line for the log
---@return boolean|nil dropped the trader's records in today's form were dropped, not converted
function Gone.ConvertStep()
    local guildId = nil
    for id, record in pairs(Traders()) do
        if TodaysPart(record) and (not guildId or id < guildId) then
            guildId = id
        end
    end
    if not guildId then
        return nil
    end
    local record = Traders()[guildId]
    if record.v ~= 2 then
        record.old = { blocks = record.blocks, bn = record.bn, bo = record.bo, n = record.n or 0 }
        record.blocks, record.bn, record.bo, record.n, record.v = {}, {}, {}, 0, 2
    end
    local old = record.old
    local take = math.min(BATCH_BLOCKS, #old.blocks)
    local records, times, added = {}, {}, {}
    local expected, read, why, clamped = 0, 0, nil, 0
    local want = { 0, 0, 0, 0, 0, 0 }     -- stack, price, hours, kind, window, left, added up
    local keyOfPlace = {}
    for k = 1, take do
        local block = old.blocks[k]
        expected = expected + StoreUtils.CountSales(block)
        GoneUtils.Each(block, function(key, stack, price, goneAt, kind, windowHours, leftHours)
            read = read + 1
            local itemId = StoreUtils.ItemNumbers(key)
            local place = itemId and Store.PlaceOfKey(key, itemId)
            if itemId and not place then
                place = Store.Place(StoreUtils.ItemText(key, 0, ""), itemId)
                added[#added + 1] = place
            end
            local text, said = GoneUtils.Encode(place or 0, stack, price, goneAt, kind, windowHours, leftHours)
            if not text then
                why = why or GSL.Fmt("a record of %s refused (%s)", tostring(key), tostring(said))
                return
            end
            if said then
                clamped = clamped + 1
            end
            keyOfPlace[place] = key
            records[#records + 1], times[#times + 1] = text, goneAt
            GoneUtils.EachPacked(text, function(_place, s, p, at, kd, w, l)
                want[1], want[2], want[3], want[4], want[5], want[6] = want[1] + s, want[2] + p, want[3] + at, want[4] + kd, want[5] + w, want[6] + l
            end)
        end)
    end
    if not why and read ~= expected then
        why = GSL.Fmt("%d record(s) read of the %d its blocks hold", read, expected)
    end
    if not why then
        -- Read back: every record written, its item's key that of the record it was made from.
        local got, count, keyOf = { 0, 0, 0, 0, 0, 0 }, 0, GoneUtils.KeyCache()
        for _, text in ipairs(records) do
            GoneUtils.EachPacked(text, function(place, s, p, at, kd, w, l)
                count = count + 1
                got[1], got[2], got[3], got[4], got[5], got[6] = got[1] + s, got[2] + p, got[3] + at, got[4] + kd, got[5] + w, got[6] + l
                if keyOf[place] ~= keyOfPlace[place] then
                    why = why or GSL.Fmt("place %d reads back as %s, not %s", place, tostring(keyOf[place]), tostring(keyOfPlace[place]))
                end
            end)
        end
        for index = 1, 6 do
            if got[index] ~= want[index] then
                why = why or "what was written does not read back as what was read"
            end
        end
        if count ~= read then
            why = why or GSL.Fmt("%d record(s) written of the %d read", count, read)
        end
    end
    local name = tostring(record.name or guildId)
    if why then
        for index = #added, 1, -1 do
            Store.FreePlace(added[index])
        end
        local lost = old.n or 0
        record.old = nil
        generation = generation + 1
        ToldChanged("a store's gone listings dropped")
        return GSL.Fmt("the gone listings of %s (%d) could not be converted (%s): its %d record(s) in today's form dropped alone, the others go on", name, guildId, why, lost), true
    end
    StoreUtils.Pack(record.blocks, record.bn, record.bo, records, times)
    record.n = (record.n or 0) + #records
    local blocks, bn, bo = {}, {}, {}
    for k = take + 1, #old.blocks do
        blocks[#blocks + 1], bn[#bn + 1], bo[#bo + 1] = old.blocks[k], old.bn[k], old.bo[k]
    end
    old.blocks, old.bn, old.bo, old.n = blocks, bn, bo, math.max(0, (old.n or 0) - read)
    if #blocks == 0 then
        record.old = nil
    end
    generation = generation + 1
    return GSL.Fmt("the gone listings of %s (%d): %d record(s) in the packed form (%d block(s) of today's), %d block(s) left in today's form%s", name, guildId, #records, take, #blocks,
        clamped > 0 and GSL.Fmt(", %d kept at a field's limit", clamped) or "")
end

GSL.Gone = Gone
