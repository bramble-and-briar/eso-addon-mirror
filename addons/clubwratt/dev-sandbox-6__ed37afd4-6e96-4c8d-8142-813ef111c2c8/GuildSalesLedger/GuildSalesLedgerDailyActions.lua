-- GuildSalesLedgerDailyActions.lua: the daily pass over what the add-on keeps (the design study's step 5).
--
-- The user, 2026-12-06 15:20: "I think our main priority is going to be the memory usage, which
-- means some sort of optimizations with the database and compressing old data, with occasional
-- (daily) migrations where we discard old data." Once a day the pass drops what has aged out
-- and sheds what no reader counts; each slice of it a job of its own on the add-on's queue.
--
-- Its slices, in order (each replaces one unit whole, so a save between two leaves every part
-- sound; the day is written last, so a pass cut short runs again at the next load and finds done
-- what was done):
--   1. the scans past 30 days dropped (Scan.DropOutdated: through 0.32.0 at every load);
--   2. the scans past 3 days looked at, then one slice a scan due to shed (Daily.ShedScan);
--   3. the gone listings folded (coder-gone's order): Gone.CapTimes and Gone.FoldDue, a slice a
--      span of single records (again while it says more), FoldDue again, a slice a day of lines
--      past 14 days (Gone.FoldDay), a slice a week past 90 days (Gone.DropWeek);
--   4. the sales folded alike (coder-sales' order): Store.SalesCapTimes and SalesFoldDue, a slice
--      a guild's single sales (FoldSalesSingles, again while more), SalesFoldDue again, a slice a
--      guild's day (FoldSalesDay), a slice a guild's week (DropSalesWeek) past 90 days;
--   5. the journal of the player's own trades (gsl-trades, 2026-12-07): past 180 days, then the oldest past 12,000 a
--      kind, dropped in one slice (Trades.Prune), between the sales and the drop of old writs;
--   6. the drop of old writs until done once, its line every pass; the master writs kept without what they ask for
--      counted (Daily.CountStep), a line every pass;
--   7. the one item list tidied (Daily.TidyItems), and the day written (passDay).
-- The user, 2026-12-06 15:44: "if it's older than 3 days or there are already 100 listings, we
-- can drop the rest and archive them" (the folds' 3 days and 100); 15:20: "I think 90d, 30d, 2w,
-- week, and 3 days make sense for tallies" (the lines' reach of 90 days).
--
-- When (the design study, and the plan's D6): at the first UI load of a day, 30 s after the world
-- was entered at the soonest (Daily.Arrived). Each slice is enqueued only while the gate is open
-- (Daily.Gate: 30 s after arrival, no trader's screen, no scan, the Market's index not being built,
-- the add-on pool clear of the mark where a scan stops by the pass's own cost), so a closed gate
-- never holds the queue; a pass held back goes on when it opens. A player who stays logged in past
-- midnight gets the pass at the next UI load, not in the middle of play.
--
-- Records in a form saved before 0.34.0 (a scan with an item list of its own, gone listings or
-- sales as text) are kept in their form: no code converts them any more (James, 2026-12-08 about
-- 00:05: "Okay, yeah, feel free to remove conversion code."; on his console everything was converted
-- at 0.34.0, console.log L11740, and no load since found anything to convert). One rule for every
-- kind, asked in one place (StoreUtils, "older forms"): passed over by every prune, fit and count of
-- room, counted at the arrival (Daily.OlderForms) and said in one line a load only when there is any,
-- read as before by the readers of both forms. (Writers that touch one keep it in its form:
-- ARCHITECTURE.md, "Older forms".)
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local Store = GSL.Store
local ScanUtils = GSL.ScanUtils
local GoneUtils = GSL.GoneUtils
local Query = GSL.Query
local Scan = GSL.Scan

local Daily = {}

-- ---------------------------------------------------------------- a scan past 3 days sheds what has run out

---Shed a trader's scan, and the base a scan stopped early carries, where it is due
---(ScanUtils.Sheds: past the price rule's 3 days, 15 percent or more of what it holds run out).
---A base is cut where the scan carrying it began at the latest: that scan, taken up again and
---ended, is compared with it, and its pages read before the pass may hold a listing put up
---again that a comparison would match. One slice of the pass: the scan's blocks written again whole.
---@param guildId integer
---@param now integer
---@return integer listings shed
---@param record any a trader's record
---@param now integer
---@return integer|nil cut where the scan's own listings count as run out, where it is due to shed
---@return integer|nil baseCut the same for the base it carries
local function ShedCuts(record, now)
    if not (ScanUtils.Valid(record) and ScanUtils.IsPacked(record)) then
        return nil, nil
    end
    local cut, baseCut = now - ScanUtils.SHED_MARGIN_S, nil
    local base = record.base
    if ScanUtils.Valid(base) and ScanUtils.IsPacked(base) then
        baseCut = math.min(cut, (record.t0 or now) - GoneUtils.TOLERANCE_S)
        if not ScanUtils.Sheds(base, now, baseCut) then
            baseCut = nil
        end
    end
    return ScanUtils.Sheds(record, now, cut) and cut or nil, baseCut
end

function Daily.ShedScan(guildId, now)
    local record = Store.Traders()[guildId]
    local cut, baseCut = ShedCuts(record, now)
    local shed = 0
    if cut then
        shed = shed + ScanUtils.Shed(record, cut)
    end
    if baseCut then
        shed = shed + ScanUtils.Shed(record.base, baseCut)
    end
    if shed > 0 then
        ScanUtils.Seal(record)
    end
    return shed
end

---@param now integer
---@return integer[] the traders whose scan, or the base it carries, is due to shed, lowest id first
function Daily.ShedDue(now)
    local ids = {}
    for guildId, record in pairs(Store.Traders()) do
        local cut, baseCut = ShedCuts(record, now)
        if cut or baseCut then
            ids[#ids + 1] = guildId
        end
    end
    table.sort(ids)
    return ids
end

-- ---------------------------------------------------------------- the one item list tidied
-- The design study: "read the three item digits of every record, mark the places named, free the
-- others; a freed place is given to the next new item". A place is named by a listing of a scan
-- (a base a scan stopped early carries too), a single gone listing or a gone line; the sales keep
-- their own list (world.items) and its renumbering (QueryActions). One slice, at the pass's end,
-- after the scans were dropped and shed and the gone listings folded.

---@return table<integer, boolean> the places of the one item list some record names
function Daily.MarkPlaces()
    local R, named, dict = StoreUtils.ReadDigits, {}, Store.Dict()
    -- (One slot a place, in the table's array part: a mark costs no hash node.)
    for place = 1, #dict do
        named[place] = false
    end
    for _, record in pairs(Store.Traders()) do
        local scan = record
        for _ = 1, 2 do
            if ScanUtils.Valid(scan) and ScanUtils.IsPacked(scan) then
                for _, block in ipairs(scan.blocks) do
                    for p = 1, #block - 14, 15 do
                        named[R(block, p, 3)] = true
                    end
                end
            end
            scan = type(record) == "table" and record.base or nil
        end
    end
    local size = GoneUtils.SIZE
    for _, record in pairs(Store.Gone().traders or {}) do
        if GoneUtils.Valid(record) and record.v == 2 then
            for _, block in ipairs(record.blocks) do
                for p = 1, #block - size + 1, size do
                    named[R(block, p, 3)] = true
                end
            end
        end
    end
    GSL.Gone.MarkLinePlaces(named)
    return named
end

---Tidy the one item list: free every place no record names (Store.FreeUnnamed).
---@return integer places freed
function Daily.TidyItems()
    return Store.FreeUnnamed(Daily.MarkPlaces())
end

-- ---------------------------------------------------------------- CLEANUP PASS: master writs saved before 0.34.0 dropped
-- Cleanup-pass material: this section, its marker (Store.WritsDropped), Scan.DropItems and the
-- `places` of ScanUtils.Shed, StoreUtils.HasFourNumbers / IsOldWrit and their checks are removed
-- before the add-on is published to others (the owner, 2026-12-06: "Any migration code that we
-- add, we're going to have to remove anyway").
-- The owner, 2026-12-07 about 00:55: "Im realizing we might be able to just drop listings and sales
-- data for writs that didnt have the full information right, and keep the rest of the data?"
-- Through 0.33.x every master writ of one id, quality and reward was saved under four numbers,
-- what it asked for lost (StoreUtils.KeyOfLink keeps it from 0.34.0): those records show in the
-- Market as writ rows with no requirement and a price mixed from writs asking different things,
-- can never be told apart again, and no new writ matches them. The drop, a step of the daily pass
-- before the tidy of the item list, each step a slice:
--   find   the entries of both item lists (the scans' and gone listings' one list, the sales' own)
--          that are old writs (StoreUtils.IsOldWrit): a key of four numbers, its fourth not 0
--          (StoreUtils.MayBeOldWrit: a writ's reward is there), whose item id the saved
--          answers do not already settle as no writ is asked its type of the game, once an id, at
--          most WRIT_ASKS ids and WRIT_LOOKS entries a slice;
--   scans  a slice a trader whose scan names one (Scan.DropItems);
--   gone   a slice a trader whose single gone listings name one (Gone.DropPlaces), then a slice a
--          day or week of folded lines that names one (Gone.DropLinePlaces);
--   sales  a slice a guild that holds a sale of one, single or in a day's or week's line
--          (Store.DropSalesOf; its count of sales held put right);
-- then `done`, and the pass writes the marker; the tidy that follows frees the places.
-- When it runs: as a step of the daily pass, so first at the first UI load of a console day after the version
-- that brought it. A version that comes in after that day's pass has run waits for the next day. So it was on the
-- owner's console: the drop came with 0.37.2 on 2026-12-07, that day's pass had run under 0.35.0 (console.log
-- L12390-12391, day 20794), and every later load of that log is the same day (0.50.0's, L24128). An old writ
-- stayed in the Market (L17697: 153738:6:1:816000, a Master Jewelry Crafter Writ), its tooltip handed the link
-- of its four numbers, 0 in fields 7 to 12, with nothing to say. The owner, 2026-12-08 about 00:05: "I
-- noticed there were still some writs in my index that didn't have a description in the tooltip. I assumed that
-- those were from old scans and just never got dropped."
local WRIT_ASKS = 100       -- item ids asked of the game a slice at most (a first question costs pool no collection returns)
local WRIT_LOOKS = 2000     -- entries of the item lists looked at a slice at most
-- The saved answers' categories no master writ is filed under (FinderActions' AskCategory: by type
-- or tab; a writ is under neither of these, nor in the craft bag).
local NO_WRIT_CATEGORY = { furnishing = true, recipe = true, motif = true, gear = true, setgear = true, companion = true, material = true }

---@param itemId integer
---@return boolean the game's saved answers say the item is no master writ (no question needed)
local function SaysNoWrit(itemId)
    local Answers = GSL.Answers
    if not Answers then
        return false
    end
    -- (A writ goes for its own fields, Item's FIELD_TYPES: a saved "no" of that is a no here; a set piece is gear.)
    if Answers.Own(itemId) == false or Answers.Piece(itemId) then
        return true
    end
    return NO_WRIT_CATEGORY[Answers.Category(itemId) or ""] == true
end

---@return table a drop's state, held by the pass between its slices and let go when it ends
function Daily.NewWritDrop()
    return { step = "find", list = 1, at = 0, places = {}, items = {}, asked = {}, calls = 0, mostAsks = 0, findSlices = 0,
        listings = 0, scans = 0, gone = 0, goneTraders = 0, goneLines = 0, sales = 0, salesLines = 0, guilds = 0, bytes = 0 }
end

---Keep each entry of `set` (position -> text) where `list` still holds that text there; one that
---moved (the sales' list renumbered between two slices) is found again by its text.
local function Settle(set, list)
    local moved = nil
    for at, text in pairs(set) do
        if list[at] ~= text then
            moved = moved or {}
            moved[text] = true
        end
    end
    if not moved then
        return set
    end
    local settled = {}
    for at = 1, #list do
        local text = list[at]
        if set[at] == text or moved[text] then
            settled[at] = text
        end
    end
    return settled
end

---@return boolean blocks of `size`-byte records name an item (their first three digits) of `set`
local function BlocksName(blocks, size, set)
    local R = StoreUtils.ReadDigits
    for _, block in ipairs(blocks or {}) do
        for p = 1, #block - size + 1, size do
            if set[R(block, p, 3)] then
                return true
            end
        end
    end
    return false
end

local function FindStep(w)
    w.findSlices = w.findSlices + 1
    local lists = { Store.Dict(), Store.Items() }
    local writType = rawget(_G, "ITEMTYPE_MASTER_WRIT")
    local asks, looks = 0, 0
    while w.list <= 2 and looks < WRIT_LOOKS do
        local text = lists[w.list][w.at + 1]
        if text == nil then
            w.list, w.at = w.list + 1, 0
        else
            if text ~= "" and StoreUtils.MayBeOldWrit(text) then
                local itemId = StoreUtils.ItemNumbers(text)
                if itemId and not SaysNoWrit(itemId) then
                    local known = w.asked[itemId]
                    if known == nil then
                        if asks >= WRIT_ASKS then
                            break       -- (this entry first, next slice)
                        end
                        asks = asks + 1
                        local key = StoreUtils.KeyOfItem(text)
                        local link = key and StoreUtils.LinkOfKey(key)
                        known = link and GSL.Item.TypeOf(link) or false
                        w.asked[itemId], w.calls = known, w.calls + 1
                    end
                    if StoreUtils.IsOldWrit(text, known or nil, writType) then
                        local set = w.list == 1 and w.places or w.items
                        set[w.at + 1] = text
                    end
                end
            end
            looks = looks + 1
            w.at = w.at + 1
        end
    end
    w.mostAsks = math.max(w.mostAsks, asks)
    if w.list <= 2 then
        return GSL.Fmt("old writs: %d entr(ies) looked at, %d item id(s) asked", looks, asks)
    end
    w.asked = nil
    w.step = "scans"
    return GSL.Fmt("old writs: found, %d item id(s) asked in all", w.calls)
end

---One slice of the drop: a step of `find`, or one store's unit.
---@param w table Daily.NewWritDrop's
---@return string what the slice did
function Daily.WritStep(w)
    if w.step == "find" then
        return FindStep(w)
    end
    if w.step == "scans" then
        if not w.due then
            w.due, w.dueAt = {}, 0
            if next(w.places) then
                for guildId, record in pairs(Store.Traders()) do
                    if ScanUtils.Valid(record) and ScanUtils.IsPacked(record) then
                        local base = record.base
                        if BlocksName(record.blocks, 15, w.places) or (ScanUtils.Valid(base) and ScanUtils.IsPacked(base) and BlocksName(base.blocks, 15, w.places)) then
                            w.due[#w.due + 1] = guildId
                        end
                    end
                end
                table.sort(w.due)
            end
            if #w.due > 0 then
                return GSL.Fmt("old writs: %d scan(s) name them", #w.due)
            end
        end
        w.dueAt = w.dueAt + 1
        local guildId = w.due[w.dueAt]
        if w.dueAt >= #w.due then
            w.step, w.due = "gone", nil
        end
        if not guildId then
            return "old writs: no scan names them"
        end
        w.places = Settle(w.places, Store.Dict())
        local dropped = Scan.DropItems(guildId, w.places)
        if dropped > 0 then
            w.listings, w.scans, w.bytes = w.listings + dropped, w.scans + 1, w.bytes + dropped * 15
        end
        return GSL.Fmt("old writs: scan of %d: %d listing(s) dropped", guildId, dropped)
    end
    if w.step == "gone" then
        if not w.due then
            w.due, w.dueAt = {}, 0
            if next(w.places) then
                for guildId, record in pairs(Store.Gone().traders or {}) do
                    if GoneUtils.Valid(record) and record.v == 2 and BlocksName(record.blocks, GoneUtils.SIZE, w.places) then
                        w.due[#w.due + 1] = { guildId }
                    end
                end
                table.sort(w.due, function(a, b) return a[1] < b[1] end)
                GoneUtils.EachSpan(GSL.Gone.Lines(), function(span, number, blocks)
                    if BlocksName(blocks, GoneUtils.LINE_SIZE, w.places) then
                        w.due[#w.due + 1] = { span, number }
                    end
                end)
            end
            if #w.due > 0 then
                return GSL.Fmt("old writs: %d trader(s) and span(s) of gone listings name them", #w.due)
            end
        end
        w.dueAt = w.dueAt + 1
        local entry = w.due[w.dueAt]
        if w.dueAt >= #w.due then
            w.step, w.due = "sales", nil
        end
        if not entry then
            return "old writs: no gone listing names them"
        end
        w.places = Settle(w.places, Store.Dict())
        if entry[2] == nil then
            local dropped = GSL.Gone.DropPlaces(entry[1], w.places)
            if dropped > 0 then
                w.gone, w.goneTraders, w.bytes = w.gone + dropped, w.goneTraders + 1, w.bytes + dropped * GoneUtils.SIZE
            end
            return GSL.Fmt("old writs: gone listings of %d: %d dropped", entry[1], dropped)
        end
        local dropped = GSL.Gone.DropLinePlaces(entry[1], entry[2], w.places)
        w.goneLines, w.bytes = w.goneLines + dropped, w.bytes + dropped * GoneUtils.LINE_SIZE
        return GSL.Fmt("old writs: gone lines of %s %d: %d dropped", entry[1], entry[2], dropped)
    end
    if w.step == "sales" then
        if not w.due then
            w.due, w.dueAt = {}, 0
            if next(w.items) then
                w.items = Settle(w.items, Store.Items())
                for _, guildId in ipairs(Store.GuildIds()) do
                    local record = Store.Record(guildId)
                    local named = BlocksName(record.blocks, StoreUtils.SALE_SIZE, w.items)
                    Store.EachLineSpan(record, function(_span, _number, blocks)
                        named = named or BlocksName(blocks, StoreUtils.LINE_SIZE, w.items)
                    end)
                    if named then
                        w.due[#w.due + 1] = guildId
                    end
                end
            end
            if #w.due > 0 then
                return GSL.Fmt("old writs: %d guild(s) hold sales of them", #w.due)
            end
        end
        w.dueAt = w.dueAt + 1
        local guildId = w.due[w.dueAt]
        if w.dueAt >= #w.due then
            w.step, w.due = "done", nil
        end
        if not guildId then
            return "old writs: no guild holds a sale of them"
        end
        -- (The sales' list may have been renumbered since the last slice: its positions found again.)
        w.items = Settle(w.items, Store.Items())
        local sales, lines, singles = Store.DropSalesOf(guildId, w.items)
        if sales + lines > 0 then
            w.sales, w.salesLines, w.guilds = w.sales + sales, w.salesLines + lines, w.guilds + 1
            w.bytes = w.bytes + singles * StoreUtils.SALE_SIZE + lines * StoreUtils.LINE_SIZE
        end
        return GSL.Fmt("old writs: sales of guild %d: %d sale(s) dropped, %d in %d line(s)", guildId, sales, sales - singles, lines)
    end
    return "old writs: done"
end

---The drop's one line, zero included: the places freed by the tidy after it are counted with their texts.
---@param w table
---@return string
function Daily.WritsLine(w)
    local places, texts = 0, 0
    for _, text in pairs(w.places) do
        places, texts = places + 1, texts + #text
    end
    local items = 0
    for _ in pairs(w.items) do
        items = items + 1
    end
    -- (Said at zero too: the owner, 2026-12-08 about 00:05, "I don't think the writ drop pass ever happened". Through
    -- 0.50.1 a drop that dropped nothing wrote no line, so a log could not tell it from a drop never run.)
    return GSL.Fmt("daily pass: master writs saved before 0.34.0 (what they asked for never saved) dropped: %d place(s) of the item list and %d item(s) of the sales' list; %d listing(s) in %d scan(s); %d gone listing(s) of %d trader(s) and %d gone line(s); %d sale(s) of %d guild(s), %d line(s) of them; about %d byte(s) freed; %d item id(s) asked of the game",
        places, items, w.listings, w.scans, w.gone, w.goneTraders, w.goneLines, w.sales, w.guilds, w.salesLines, w.bytes + texts, w.calls)
end

-- ---------------------------------------------------------------- CLEANUP PASS: the master writs kept without what they ask for, counted
-- (Cleanup-pass material, with the drop of old writs above: removed with it before the add-on is published to others.)
-- The owner, 2026-12-08 about 00:05: "I noticed there were still some writs in my index that didn't have a description in
-- the tooltip." Agreed with him: the drop says its count, zero included, one line counts the writs kept without what they
-- ask for, by where they are kept, and nothing more is dropped until he has seen them. A step of every daily pass, after
-- the drop (done or not), counting only: nothing is written.
-- A record is counted where its item's key has four numbers alone and its item id is a master writ's. An id is known as a
-- writ's where either item list holds a key of it with ten numbers: only a master writ's link has fields 7 to 12 set
-- (StoreUtils.KeyOfLink). Wider than the drop's rule (StoreUtils.IsOldWrit): no question to the game, and the fourth
-- number (the reward) not looked at. Narrower in one way: a writ id kept only with four numbers is not known as one.
-- Its steps, each a slice: `ids` and `mark` (each list looked at WRIT_LOOKS entries a slice), then a trader's scan, a
-- trader's gone listings or a span of gone lines, a guild's sales; a store in an older form is not read.

---@param text string an entry of an item list
---@return integer colons in its key (3: four numbers; 9: a master writ's ten)
local function KeyColons(text)
    local colons = 0
    for position = 1, #text do
        local b = string.byte(text, position)
        if b == 59 then
            break
        end
        if b == 58 then
            colons = colons + 1
        end
    end
    return colons
end

---@return integer records of `size` bytes in `blocks` whose item (their first three digits) `set` names
local function CountNamed(blocks, size, set)
    local R, n = StoreUtils.ReadDigits, 0
    for _, block in ipairs(blocks or {}) do
        for p = 1, #block - size + 1, size do
            if set[R(block, p, 3)] then
                n = n + 1
            end
        end
    end
    return n
end

---@return table a count's state, held by the pass between its slices
function Daily.NewWritCount()
    return { step = "ids", list = 1, at = 0, ids = {}, writIds = 0, places = {}, items = {}, entries = 0,
        listings = 0, scans = 0, gone = 0, goneTraders = 0, goneLines = 0, sales = 0, guilds = 0, salesLines = 0 }
end

---Walk the two item lists, WRIT_LOOKS entries a slice, calling `each(text, list, at)`.
---@return boolean the walk has ended
local function WalkLists(c, each)
    local lists = { Store.Dict(), Store.Items() }
    local looks = 0
    while c.list <= 2 and looks < WRIT_LOOKS do
        local text = lists[c.list][c.at + 1]
        if text == nil then
            c.list, c.at = c.list + 1, 0
        else
            if text ~= "" then
                each(text, c.list, c.at + 1)
            end
            looks, c.at = looks + 1, c.at + 1
        end
    end
    if c.list <= 2 then
        return false
    end
    c.list, c.at = 1, 0
    return true
end

---One slice of the count.
---@param c table Daily.NewWritCount's
---@return string what the slice did
function Daily.CountStep(c)
    if c.step == "ids" then
        local ended = WalkLists(c, function(text)
            if KeyColons(text) == 9 then
                local itemId = StoreUtils.ItemNumbers(text)
                if itemId and not c.ids[itemId] then
                    c.ids[itemId], c.writIds = true, c.writIds + 1
                end
            end
        end)
        if not ended then
            return "old writs kept: item lists looked at for writ ids"
        end
        c.step = c.writIds > 0 and "mark" or "done"
        return GSL.Fmt("old writs kept: %d writ id(s) known", c.writIds)
    end
    if c.step == "mark" then
        local ended = WalkLists(c, function(text, list, at)
            if KeyColons(text) == 3 then
                local itemId = StoreUtils.ItemNumbers(text)
                if itemId and c.ids[itemId] then
                    local set = list == 1 and c.places or c.items
                    set[at], c.entries = text, c.entries + 1
                end
            end
        end)
        if not ended then
            return "old writs kept: item lists looked at for four numbers"
        end
        c.ids = nil
        c.due, c.dueAt = {}, 0
        if c.entries > 0 then
            local ids = {}
            for guildId in pairs(Store.Traders()) do
                ids[#ids + 1] = guildId
            end
            table.sort(ids)
            for _, guildId in ipairs(ids) do
                c.due[#c.due + 1] = { "scan", guildId }
            end
            ids = {}
            for guildId in pairs(Store.Gone().traders or {}) do
                ids[#ids + 1] = guildId
            end
            table.sort(ids)
            for _, guildId in ipairs(ids) do
                c.due[#c.due + 1] = { "gone", guildId }
            end
            GoneUtils.EachSpan(GSL.Gone.Lines(), function(span, number)
                c.due[#c.due + 1] = { "lines", span, number }
            end)
            for _, guildId in ipairs(Store.GuildIds()) do
                c.due[#c.due + 1] = { "sales", guildId }
            end
        end
        c.step = "stores"
        return GSL.Fmt("old writs kept: %d entr(ies) of four numbers of a writ id", c.entries)
    end
    if c.step == "stores" then
        c.dueAt = c.dueAt + 1
        local entry = c.due[c.dueAt]
        if c.dueAt >= #c.due then
            c.step, c.due = "done", nil
        end
        if not entry then
            return "old writs kept: no store to look at"
        end
        -- (A list renumbered between two slices: its positions found again by their texts.)
        if entry[1] == "scan" then
            c.places = Settle(c.places, Store.Dict())
            local record = Store.Traders()[entry[2]]
            local n = 0
            if ScanUtils.Valid(record) and ScanUtils.IsPacked(record) then
                n = CountNamed(record.blocks, 15, c.places)
                local base = record.base
                if ScanUtils.Valid(base) and ScanUtils.IsPacked(base) then
                    n = n + CountNamed(base.blocks, 15, c.places)
                end
            end
            if n > 0 then
                c.listings, c.scans = c.listings + n, c.scans + 1
            end
            return GSL.Fmt("old writs kept: scan of %d: %d", entry[2], n)
        end
        if entry[1] == "gone" then
            c.places = Settle(c.places, Store.Dict())
            local record = (Store.Gone().traders or {})[entry[2]]
            local n = 0
            if GoneUtils.Valid(record) and record.v == 2 then
                n = CountNamed(record.blocks, GoneUtils.SIZE, c.places)
            end
            if n > 0 then
                c.gone, c.goneTraders = c.gone + n, c.goneTraders + 1
            end
            return GSL.Fmt("old writs kept: gone of %d: %d", entry[2], n)
        end
        if entry[1] == "lines" then
            c.places = Settle(c.places, Store.Dict())
            local n = 0
            GoneUtils.EachSpan(GSL.Gone.Lines(), function(span, number, blocks)
                if span == entry[2] and number == entry[3] then
                    n = n + CountNamed(blocks, GoneUtils.LINE_SIZE, c.places)
                end
            end)
            c.goneLines = c.goneLines + n
            return GSL.Fmt("old writs kept: gone lines of %s %d: %d", entry[2], entry[3], n)
        end
        c.items = Settle(c.items, Store.Items())
        local record = Store.Record(entry[2])
        if type(record) ~= "table" then
            -- (A guild gone between two slices, Forget pressed meanwhile: passed over. The review of gsl-cleanup, S1.)
            return GSL.Fmt("old writs kept: guild %d: gone", entry[2])
        end
        -- (Blocks of today's text, saved before 0.34.0, are not read: an older form is left alone.)
        local packed = {}
        for _, block in ipairs(record.blocks or {}) do
            if StoreUtils.IsPackedSales(block) then
                packed[#packed + 1] = block
            end
        end
        local singles, lines = CountNamed(packed, StoreUtils.SALE_SIZE, c.items), 0
        Store.EachLineSpan(record, function(_span, _number, blocks)
            lines = lines + CountNamed(blocks, StoreUtils.LINE_SIZE, c.items)
        end)
        if singles + lines > 0 then
            c.sales, c.salesLines, c.guilds = c.sales + singles, c.salesLines + lines, c.guilds + 1
        end
        return GSL.Fmt("old writs kept: guild %d: %d and %d in lines", entry[2], singles, lines)
    end
    return "old writs kept: done"
end

---The count's one line, every daily pass.
---@param c table
---@return string
function Daily.KeptLine(c)
    return GSL.Fmt("daily pass: master writs kept without what they ask for (a key of four numbers, of an item id kept elsewhere with a writ's ten): %d listing(s) in %d scan(s); %d gone listing(s) of %d trader(s) and %d gone line(s); %d sale(s) of %d guild(s) and %d sales line(s); %d writ id(s) known, %d entr(ies) of the item lists of four numbers of them",
        c.listings, c.scans, c.gone, c.goneTraders, c.goneLines, c.sales, c.guilds, c.salesLines, c.writIds, c.entries)
end

-- ---------------------------------------------------------------- the pass, a slice a job

local RETRY_MS = 5000          -- the gate closed: looked at again this much later
local SLICE_GAP_MS = 250       -- between two slices: at most two of them between two of the queue's collections (its pacing: one in half a second at the most)
-- What a pass may raise the add-on pool by, at most: it is not begun, nor a slice enqueued,
-- within this of the mark where a scan stops (Scan.POOL_STOP_MB). Measured (coder-daily's probe,
-- LuaJIT with its own collector stopped, the queue's collection between slices): the heap's
-- highest point over where the pass began 2.10 MB for the first pass after the conversion at the
-- owner's scale, 2.27 with a full gone store (90,000), 1.81 and 2.28 a day on.
Daily.COST_MB = 3

local pass = nil               -- the pass under way this load: { day, now, phase, ... }
local queued = nil             -- its slice on the queue, until its Done
local due = false              -- a look at the gate is scheduled
local heldSaid = nil           -- the reason the pass was last said to be held back (said once)

---@param now integer seconds since 1970
---@return integer the day it falls on, by the console's own clock (its midnight; UTC where the client does not say)
function Daily.Today(now)
    local sinceMidnight = rawget(_G, "GetSecondsSinceMidnight")
    local since = type(sinceMidnight) == "function" and tonumber(sinceMidnight()) or (now % 86400)
    return math.floor((now - since) / 86400 + 0.5)
end

local WAIT_AFTER_ARRIVAL_MS = 30000     -- the arrival is the pool's peak: every add-on works then
local arrivedMs = nil                   -- GetGameTimeMilliseconds() when the world was entered (Main's arrival)

---The quiet moment the pass's slices, the fold of sales read late (QueryActions' FoldKick) and the
---copy of TSC's averages wait for: 30 s after the world was entered, no trader's screen, no scan,
---the Market's index not being built or put right (they read the scans' blocks by position).
---@return boolean open
---@return string why it is closed
function Daily.Quiet()
    if not arrivedMs then
        return false, "the world was not entered yet"
    end
    if GetGameTimeMilliseconds() - arrivedMs < WAIT_AFTER_ARRIVAL_MS then
        return false, "less than 30 s since the world was entered"
    end
    -- The game's own test of a trader's screen (ZO_TradingHouseSearch:IsAtTradingHouse, tradinghouse_shared.lua).
    local interaction = rawget(_G, "GetInteractionType")
    if type(interaction) == "function" and interaction() == rawget(_G, "INTERACTION_TRADINGHOUSE") then
        return false, "a trader's screen is up"
    end
    if Scan.IsScanning() or (GSL.Deals and GSL.Deals.IsTurning()) then
        return false, "a scan runs"
    end
    if GSL.Finder and GSL.Finder.Busy and GSL.Finder.Busy() then
        return false, "the Market's index is being built or put right"
    end
    return true, ""
end

---@return boolean open
---@return string why it is closed
function Daily.Gate()
    local open, why = Daily.Quiet()
    if not open then
        return false, why
    end
    local used = GSL.PoolMb()
    if used and used + Daily.COST_MB >= Scan.POOL_STOP_MB then
        return false, GSL.Fmt("the add-on pool is at %.1f MB, within the pass's %d MB of the %d where a scan stops", used, Daily.COST_MB, Scan.POOL_STOP_MB)
    end
    return true, ""
end

---What the add-on holds by its own count (Lua 5.1's sizes): the sales, the scans, the one item list, the listings that went.
---@return number MB
local function HeldMb()
    local _, _, sales = Store.Totals()
    local _, _, scans = Scan.Totals()
    local dict = Store.DictBytes()
    local gone = GSL.Gone and select(2, GSL.Gone.Totals()) or 0
    return (sales + scans + dict + (tonumber(gone) or 0)) / (1024 * 1024)
end

---The records kept in a form saved before 0.34.0, counted (above: left as they are).
---@return table { scans, bases, gone, goneOld, guilds, blocks }
function Daily.OlderForms()
    local n = { scans = 0, bases = 0, gone = 0, goneOld = 0, guilds = 0, blocks = 0 }
    for _, record in pairs(Store.Traders()) do
        if StoreUtils.OlderScan(record) then
            if record.v ~= 2 then
                n.scans = n.scans + 1
            else
                n.bases = n.bases + 1
            end
        end
    end
    for _, record in pairs(Store.Gone().traders or {}) do
        if GoneUtils.Valid(record) then
            if StoreUtils.OlderGone(record) then
                n.gone = n.gone + 1
            elseif type(record.old) == "table" then
                n.goneOld = n.goneOld + 1
            end
        end
    end
    for _, guildId in ipairs(Store.GuildIds()) do
        local blocks = 0
        for _, block in ipairs(Store.Record(guildId).blocks or {}) do
            if StoreUtils.OlderSales(block) then
                blocks = blocks + 1
            end
        end
        if blocks > 0 then
            n.guilds, n.blocks = n.guilds + 1, n.blocks + blocks
        end
    end
    return n
end

---Main's arrival (the first entry into the world of a UI load): the records of an older form
---counted and said where there is any (StoreUtils.OlderLine), and the pass looked at 30 s from here.
function Daily.Arrived()
    if arrivedMs then
        return
    end
    arrivedMs = GetGameTimeMilliseconds()
    -- (The pass scheduled first, so a count that threw would not keep it from its day. Daily.Kick is below: read at the call.)
    zo_callLater(GSL.Guard("DailyAfterArrival", function() Daily.Kick() end), WAIT_AFTER_ARRIVAL_MS)
    -- (Through 0.53.0 the line was said at every load, zeros included; his console said zeros, console.log L25357.)
    local line = StoreUtils.OlderLine(Daily.OlderForms())
    if line then
        GSL.Log("%s", line)
    end
end

local function Begin(now)
    local scans, past30, past3 = 0, 0, 0
    for _, record in pairs(Store.Traders()) do
        if ScanUtils.Valid(record) then
            scans = scans + 1
            if now - record.at > ScanUtils.MAX_AGE_S then
                past30 = past30 + 1
            else
                -- (and the base a scan stopped early carries: shed alike)
                for _, scan in ipairs({ record, record.base }) do
                    if ScanUtils.Valid(scan) and now - scan.at > ScanUtils.FRESH_S then
                        past3 = past3 + 1
                    end
                end
            end
        end
    end
    local sales = Store.Totals()
    local gone = GSL.Gone.Totals()
    local _, places = Store.DictBytes()
    pass = { day = Daily.Today(now), now = now, phase = "drop", slices = 0, workMs = 0, begunMs = GetGameTimeMilliseconds(), heldBefore = HeldMb(),
        dropped = 0, shedScans = 0, shedListings = 0, salesFolded = 0, goneFolded = 0, linesMoved = 0, linesDropped = 0, freed = 0, tradesBought = 0, tradesSold = 0 }
    local Trades = GSL.Trades
    GSL.Log("daily pass: begun for day %d: %d scan(s) kept, %d past 30 days to drop, %d past 3 days to look at; %d sale(s) and %d gone listing(s) kept; %d place(s) in the item list; %d purchase(s) and %d own sale(s) in the trades journal; the add-on holds %.2f MB by its own count; %s",
        pass.day, scans, past30, past3, sales, gone, places, Trades and Trades.Count("bought") or 0, Trades and Trades.Count("sold") or 0, pass.heldBefore, GSL.MemText())
end

local function Finish()
    local p = pass
    Store.SetPassDay(p.day)
    Store.ReleaseLookup()     -- (the lookup the pass tidied the item list through: not held on, Store.ReleaseLookup)
    GSL.Log("daily pass: finished for day %d: %d scan(s) dropped, %d scan(s) shed of %d listing(s), %d sale(s) and %d gone listing(s) folded, %d line(s) moved into their weeks and %d dropped, %d place(s) of the item list freed, %d purchase(s) and %d own sale(s) of the trades journal dropped; %d slice(s), %d ms of work over %d s; the add-on holds %.2f MB by its own count, %.2f before; %s",
        p.day, p.dropped, p.shedScans, p.shedListings, p.salesFolded, p.goneFolded, p.linesMoved, p.linesDropped, p.freed, p.tradesBought, p.tradesSold, p.slices, p.workMs, math.floor((GetGameTimeMilliseconds() - p.begunMs) / 1000),
        HeldMb(), p.heldBefore, GSL.MemText())
    p.phase = "done"
end

-- One slice: one unit of the phase the pass stands in, then the phase moves on where it is done.
-- @return string what the slice did (the Debug line)
local function RunSlice()
    local p, now = pass, pass.now
    if p.phase == "drop" then
        p.dropped = Scan.DropOutdated()
        p.phase = "shed"
        return "scans past 30 days dropped: " .. p.dropped
    end
    if p.phase == "shed" then
        if not p.shedIds then
            p.shedIds, p.shedAt = Daily.ShedDue(now), 0
        end
        p.shedAt = p.shedAt + 1
        local guildId = p.shedIds[p.shedAt]
        if p.shedAt >= #p.shedIds then
            p.phase = "gone"
        end
        if not guildId then
            return "scans past 3 days looked at: none to shed"
        end
        local shed = Daily.ShedScan(guildId, now)
        if shed > 0 then
            p.shedScans, p.shedListings = p.shedScans + 1, p.shedListings + shed
        end
        return GSL.Fmt("scan of %d shed: %d listing(s)", guildId, shed)
    end
    if p.phase == "gone" then
        local Gone = GSL.Gone
        if not p.goneDue then
            p.goneCaps = Gone.CapTimes(now)
            p.goneDue, p.goneAt = Gone.FoldDue(now, p.goneCaps), 1
            return GSL.Fmt("gone listings: %d span(s) of single listings due", #p.goneDue.singles)
        end
        local group = p.goneDue.singles[p.goneAt]
        if group then
            local folded, more = Gone.FoldSingles(group, now, p.goneCaps)
            p.goneFolded = p.goneFolded + folded
            if not more then
                p.goneAt = p.goneAt + 1
            end
            return GSL.Fmt("gone listings of %s %d folded: %d", group.span, group.number, folded)
        end
        if not p.goneLines then
            -- (What went into a day's line just now may be past 14 days: due anew.)
            local again = Gone.FoldDue(now, p.goneCaps)
            p.goneLines, p.goneLineAt = {}, 0
            for _, day in ipairs(again.days) do
                p.goneLines[#p.goneLines + 1] = { "days", day }
            end
            for _, week in ipairs(again.weeks) do
                p.goneLines[#p.goneLines + 1] = { "weeks", week }
            end
        end
        p.goneLineAt = p.goneLineAt + 1
        local entry = p.goneLines[p.goneLineAt]
        if p.goneLineAt >= #p.goneLines then
            p.phase = "sales"
        end
        if not entry then
            return "gone lines: none due"
        end
        if entry[1] == "days" then
            p.linesMoved = p.linesMoved + Gone.FoldDay(entry[2], now)
        else
            p.linesDropped = p.linesDropped + Gone.DropWeek(entry[2], now)
        end
        return GSL.Fmt("gone lines of %s %d", entry[1], entry[2])
    end
    if p.phase == "sales" then
        if not p.salesDue then
            p.salesCaps = Store.SalesCapTimes(now)
            p.salesDue, p.salesAt = Store.SalesFoldDue(now, p.salesCaps), 1
            return GSL.Fmt("sales: %d guild(s) with single sales due", #p.salesDue.singles)
        end
        local guildId = p.salesDue.singles[p.salesAt]
        if guildId then
            local folded, more = Store.FoldSalesSingles(guildId, now, p.salesCaps)
            p.salesFolded = p.salesFolded + folded
            if not more then
                p.salesAt = p.salesAt + 1
            end
            return GSL.Fmt("sales of guild %d folded: %d", guildId, folded)
        end
        if not p.salesLines then
            local again = Store.SalesFoldDue(now, p.salesCaps)
            p.salesLines, p.salesLineAt = {}, 0
            for _, entry in ipairs(again.days) do
                p.salesLines[#p.salesLines + 1] = { "days", entry[1], entry[2] }
            end
            for _, entry in ipairs(again.weeks) do
                p.salesLines[#p.salesLines + 1] = { "weeks", entry[1], entry[2] }
            end
        end
        p.salesLineAt = p.salesLineAt + 1
        local entry = p.salesLines[p.salesLineAt]
        if p.salesLineAt >= #p.salesLines then
            p.phase = "trades"
        end
        if not entry then
            return "sales lines: none due"
        end
        if entry[1] == "days" then
            p.linesMoved = p.linesMoved + Store.FoldSalesDay(entry[2], entry[3], now)
        else
            p.linesDropped = p.linesDropped + Store.DropSalesWeek(entry[2], entry[3], now)
        end
        return GSL.Fmt("sales lines of guild %d, %s %d", entry[2], entry[1], entry[3])
    end
    -- The journal of the player's own trades (TradesActions): what is past 180 days, then the oldest past 12,000 a
    -- kind, dropped, and the places no record names freed. One slice; it logs its counts.
    if p.phase == "trades" then
        p.phase = "writs"
        if not GSL.Trades then
            return "trades journal: its file did not load"
        end
        local dropped = GSL.Trades.Prune(now)
        p.tradesBought, p.tradesSold = dropped.bought, dropped.sold
        return GSL.Fmt("trades journal: %d purchase(s) and %d own sale(s) dropped", dropped.bought, dropped.sold)
    end
    -- CLEANUP PASS: master writs saved before 0.34.0 dropped (above), until it has ended once: on a
    -- later day one look at its marker and its line, and the count follows in this same slice.
    if p.phase == "writs" then
        if Store.WritsDropped() then
            -- (Every pass says where the drop stands: done already, on its day.)
            GSL.Log("daily pass: master writs saved before 0.34.0: dropped already, on day %d; not looked for again", Store.WritsDropped())
            p.phase = "writsKept"
        else
            p.writs = p.writs or Daily.NewWritDrop()
            local what = Daily.WritStep(p.writs)
            if p.writs.step == "done" then
                GSL.Log("%s", Daily.WritsLine(p.writs))
                Store.SetWritsDropped(p.day)
                p.writs, p.phase = nil, "writsKept"     -- (nothing of it held after: its places are freed by the tidy next)
            end
            return what
        end
    end
    -- The master writs kept without what they ask for, counted (above): every pass, a slice a step, its one line.
    if p.phase == "writsKept" then
        p.kept = p.kept or Daily.NewWritCount()
        local what = Daily.CountStep(p.kept)
        if p.kept.step == "done" then
            GSL.Log("%s", Daily.KeptLine(p.kept))
            p.kept, p.phase = nil, "tidy"
        end
        return what
    end
    -- The last: the item list tidied, and the day written.
    p.freed = Daily.TidyItems()
    p.phase = "finishing"
    return "the item list tidied: " .. p.freed .. " place(s) freed; the day written"
end

local Kick      -- below

local function Later(ms)
    if not due then
        due = true
        zo_callLater(GSL.Guard("DailyRetry", Kick), ms)
    end
end

---Look at the gate: enqueue the pass's next slice where it is open, look again later where it is not.
Kick = function()
    due = false
    if queued then
        return
    end
    local now = GetTimeStamp()
    if not pass then
        if Store.PassDay() == Daily.Today(now) then
            return      -- done today already
        end
    elseif pass.phase == "done" or pass.stopped then
        return
    end
    local open, why = Daily.Gate()
    if not open then
        if heldSaid ~= why then
            heldSaid = why
            GSL.Log("daily pass: held back: %s; it goes on when that clears", why)
        end
        Later(RETRY_MS)
        return
    end
    heldSaid = nil
    if not pass then
        Begin(now)
    end
    GSL.Count("dailySlices")
    queued = Query.Enqueue({
        label = "daily pass",
        -- The queue's pacing collects where the heap stands 2 MB over its reading after the last
        -- collection, at most once in half a second (QueryActions' PaceCollector). A slice after
        -- the first goes on from the slice before it (`continues`), so the rise is counted over
        -- the pass's slices together and the garbage of slices under 2 MB each is collected all
        -- the same; and the slices come SLICE_GAP_MS apart, so that no more than two of them fall
        -- between two collections. (Through the storage rework's own branch the slices ran back
        -- to back and carried the queue's reading of the pool from job to job: the pacing of
        -- 0.32.1 goes by the heap, and back to back a pass made megabytes inside its half second.)
        continues = pass.slices > 0,
        Step = function(job)
            -- The gate again, as the queue reaches the slice: it was open when the slice was enqueued,
            -- and a job ahead of it can take seconds, in which a trader is opened or a scan begun
            -- (the review of the storage release, S2). Closed: nothing is done, and the slice is
            -- asked for again (Done's Later, then Kick, which waits for the gate).
            if not Daily.Gate() then
                return true
            end
            local startedMs = GetGameTimeMilliseconds()
            local ok, what = GSL.SafeCall("DailySlice", RunSlice)
            local ms = GetGameTimeMilliseconds() - startedMs
            pass.slices, pass.workMs = pass.slices + 1, pass.workMs + ms
            if ok then
                GSL.Debug("daily pass: slice %d: %s, %d ms", pass.slices, tostring(what), ms)
                if pass.phase == "finishing" then
                    -- The day written last, with the pass's closing line (its slices and time counted whole).
                    Finish()
                end
            else
                pass.stopped = true
                Store.ReleaseLookup()
                GSL.Log("daily pass: stopped: slice %d threw (%s); the day is not written, so the pass runs again at the next load", pass.slices, tostring(what))
            end
            if pass.phase == "done" or pass.stopped then
                -- The pass's last slice: the queue collects twice when it ends (Query's Tidy), so what
                -- the pass made is not left standing once it has finished. Between the queue's own
                -- collections (2 MB of rise) a pass a day on left all it made standing: 1.81 MB over
                -- where it began at the owner's scale, none of it held (coder-writs' probe). The user,
                -- 2026-12-06 20:00: "the focus for development right now is just on minimizing memory".
                job.tidy = true
            end
            return true
        end,
        Done = function()
            queued = nil
            if pass.phase == "done" or pass.stopped then
                return
            end
            Later(SLICE_GAP_MS)
        end,
    })
end

---Look at the gate now: the pass begins where it is due today (30 s after the arrival, Daily.Arrived).
function Daily.Kick()
    Kick()
end

---@return table|nil the pass under way or ended this load (tests, the log)
function Daily.Pass()
    return pass
end


GSL.Daily = Daily

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("DailyActions")
end
