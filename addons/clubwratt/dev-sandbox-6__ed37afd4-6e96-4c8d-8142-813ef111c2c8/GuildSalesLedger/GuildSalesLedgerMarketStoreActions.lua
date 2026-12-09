-- GuildSalesLedgerMarketStoreActions.lua: the maintained Market store, release (a').
--
-- What it is: every figure the Market's index holds of an item (an item of the index is a "group": one item, or one gear
-- name with every kind of it), kept as one short record of text, the records in saved blocks of text under 1,800 bytes
-- (MarketStoreUtils). The store is the add-on's own saved key, `marketStore` of a world (Store.MarketStore); it is
-- derived data: it reads the scans, the sales and the listings gone, and changes none of them.
--
-- The plan it is the first release of, and James's word on it, 2026-12-08: "Yea that sounds like a good plan" (release
-- (a'): the Market still builds and reads today's index, the store filled from it; release (b): the Market reads the
-- store). His bound for the session in which both are held, 2026-12-08: "I can disable all other addons to get us more
-- headroom and make sure we start low, youd just need to make sure we dont go over 60mb growth or so while swapping".
--
-- The specification is the design document of store-design v4 and its probe (store4_probe.lua); this file ports the
-- probe's form and algorithms (its lines are named where a part comes from).
local GSL = GuildSalesLedger
local U = GSL.MarketStoreUtils
local Store = GSL.Store
local StoreUtils = GSL.StoreUtils

local MarketStore = {}

local byte, char, floor = string.byte, string.char, math.floor
local B90 = U.B90
local FIELDS, KIND, FIELDNO, LEVELS_NO = U.FIELDS, U.KIND, U.FIELDNO, U.LEVELS_NO
local GetAt, SkipAt, DigitsAt = U.GetAt, U.SkipAt, U.DigitsAt
local BlockCount, RecordSpan = U.BlockCount, U.RecordSpan
local GB_W, GP_W, MARK_W = 2, 3, 3          -- digits a group's block, a place's group, a mark
local GB_PER, GP_PER, MARK_PER = U.PerString(GB_W), U.PerString(GP_W), U.PerString(MARK_W)
local EMPTY = {}
local CAP_LOAD = U.CAP              -- (a saved text of this many bytes or more is refused at load)

-- ---------------------------------------------------------------- the store in hand
-- S: the saved table (world.marketStore). Beside it, made at load and after each write, never saved: block b's first
-- group (`first`), the group -> block lists (`gb`, packed 2 digits a group), the trader slots by id, the words' and the
-- deal keys' numbers, the marks as a set.
local S = nil
local first, gb = {}, {}
local slotOf, wordId, keyId = {}, {}, {}
-- ---------------------------------------------------------------- sets of numbers as bits
-- A set of whole numbers (groups, places) kept as the bits of numbers, 24 a number (exact in a double): marking one
-- allocates nothing once its numbers are made, which is done where the set is sized (a load, a fill's end, a building's
-- start), never in a scan's landing. (A table of [g] = true took 0.28 MB a landing in the putting right's frames of
-- test/index_lean.lua alloc, luajit, and made it fail its bound: 10.66 MB, at most 10.60.)
local BITS = 24
local POW2 = {}
for b = 0, BITS - 1 do
    POW2[b] = 2 ^ b
end
local floor = math.floor

---@param w number[] @param n integer
local function BitsSize(w, n)
    for k = #w + 1, floor((n - 1) / BITS) + 1 do
        w[k] = 0
    end
end

local function BitsHas(w, g)
    local x = w[floor((g - 1) / BITS) + 1]
    if not x or x == 0 then
        return false
    end
    local b = POW2[(g - 1) % BITS]
    return x % (b + b) >= b
end

---@return boolean added (it was not in the set)
local function BitsAdd(w, g)
    local k = floor((g - 1) / BITS) + 1
    local x = w[k]
    if not x then
        BitsSize(w, g)
        x = 0
    end
    local b = POW2[(g - 1) % BITS]
    if x % (b + b) >= b then
        return false
    end
    w[k] = x + b
    return true
end

---@return boolean removed (it was in the set)
local function BitsDel(w, g)
    local k = floor((g - 1) / BITS) + 1
    local x = w[k]
    if not x or x == 0 then
        return false
    end
    local b = POW2[(g - 1) % BITS]
    if x % (b + b) < b then
        return false
    end
    w[k] = x - b
    return true
end

---Every number of the set, ascending, into `list` (which is returned).
local function BitsList(w, list)
    for k = 1, #w do
        local x = w[k]
        if x > 0 then
            local base = (k - 1) * BITS
            for b = 0, BITS - 1 do
                if x % 2 == 1 then
                    list[#list + 1] = base + b + 1
                    x = x - 1
                end
                x = x / 2
                if x == 0 then
                    break
                end
            end
        end
    end
    return list
end

local marks, marksCount = {}, 0
MarketStore.lastLoad = nil      -- what the last Load said (tests, the load line)

-- ---------------------------------------------------------------- set aside: a fault in the store reaches nothing else
-- The release gate (RC1, RC2): a fault anywhere in the store's code or in its saved text never breaks the Market, a
-- tooltip, a scan, the capture of sales, loading or the job queue. Every call from the add-on's code into the store goes
-- through MarketStore.Call, every reader of the store's view runs under pcall (FinderActions), and every store job's step
-- and end and the store's one-second look run guarded. The first fault sets the store aside for the rest of the UI load:
-- it is recorded once, in one line; the readers take today's path with no index (Readable is false), the hooks, the
-- listener, the timer and the jobs do nothing. Its records are marked every one (S.all): events of this UI load go
-- unmarked from here, so they wait for the next index built from nothing, which replaces them.
local aside = nil               -- what threw, once the store is set aside
local OnAside = nil             -- (below: the timer and a fill waiting, stopped)

---@param label string what threw
---@param err any
function MarketStore.SetAside(label, err)
    if aside then
        return
    end
    aside = tostring(label)
    if OnAside then
        pcall(OnAside)
    end
    if type(S) == "table" and type(S.n) == "number" and S.n > 0 then
        S.all = true
    end
    -- the saved store emptied (only its own key): while aside nothing keeps it right (a place the daily pass frees keeps
    -- its old group in the saved map), so the next UI load reads none saved yet and refills from the next fresh index
    -- (the second release gate's S1)
    pcall(Store.SetMarketStore, nil)
    GSL.RecordError("market store " .. aside, tostring(err) .. "; the store is set aside for this UI load: tooltips and deal marks read as with no Market index, and it marks and works nothing until the next")
end

---@return string|nil what threw, where the store is set aside for this UI load
function MarketStore.Aside()
    return aside
end

---A call from the add-on's own code into the store (a hook), guarded: a throw sets the store aside and the caller goes
---on as in 0.53.1; once set aside, nothing is called. (GSL.SafeCall makes a table a call; this makes none, and the pool's
---hook runs at every job's step.)
---@param label string
---@param fn function
function MarketStore.Call(label, fn, ...)
    if aside then
        return
    end
    GSL.MeterEnter()        -- (whose memory it is: a door where the game calls the store itself, its one-second look)
    local ok, err = pcall(fn, ...)
    GSL.MeterLeave(label)
    if not ok then
        MarketStore.SetAside(label, err)
    end
end

---Tests: the store taken back into use (each planted fault is its own case).
function MarketStore.ResetAsideForTests()
    aside = nil
end

-- The companion rule (gsl-tsc, 2026-12-08: a companion's piece read at its own quality's figure, its Item Avg no price of
-- it) as the saved store's `cq`: a store whose records were worked out under it holds it. A store saved by 0.54.x holds
-- none: its companion pieces' records were worked out by the Item Avg, and its signature (the deal rule's and the
-- averages' stamp) does not say so; at its first load the groups of companion gear are marked (CompanionsDue,
-- ResolveSteps), and the next round works them anew (the release gate's review of gsl-tsc, S2).
local COMPANION_RULE = 1

---@return table the saved store, made empty where there is none
local function NewSaved()
    return { v = U.LAYOUT, sig = U.Signature(GSL.Deals.Rule(), 0), madeStamp = 0, stamp = 0, n = 0, at = 0, blocks = {}, places = {}, names = {}, traders = {}, words = {}, keys = {}, marks = {}, marksN = 0,
        cq = COMPANION_RULE }
end

---@return boolean the store in hand holds records worked out before the companion rule: its companion groups are to be marked
local function CompanionsDue()
    return S ~= nil and (S.n or 0) > 0 and S.cq ~= COMPANION_RULE
end

-- the group -> block lists made again from the blocks (store4_probe.lua:370-383)
local GBUF = {}
local function RebuildGb()
    local strs, m, g = {}, 0, 0
    local blocks = S.blocks
    for b = 1, #blocks do
        first[b] = g + 1
        local hi, lo = B90[floor(b / 90)], B90[b % 90]
        for _ = 1, BlockCount(blocks[b]) do
            g = g + 1
            m = m + 2
            GBUF[m - 1] = hi
            GBUF[m] = lo
            if m == GB_PER * 2 then
                strs[#strs + 1] = U.Chars(GBUF, 1, m)
                m = 0
            end
        end
    end
    for b = #first, #blocks + 1, -1 do
        first[b] = nil
    end
    if m > 0 then
        strs[#strs + 1] = U.Chars(GBUF, 1, m)
    end
    gb = strs
    return g
end

-- The same lists made aside in steps over a set of blocks (a fill's or a round's new blocks), with a buffer of their own:
-- returns nil until made, then the lists. A look at the deadline every 8 blocks.
local function GbSteps(blocks)
    local strs, m, b, mine = {}, 0, 1, {}
    return function(deadlineMs)
        while b <= #blocks do
            local hi, lo = B90[floor(b / 90)], B90[b % 90]
            for _ = 1, BlockCount(blocks[b]) do
                m = m + 2
                mine[m - 1] = hi
                mine[m] = lo
                if m == GB_PER * 2 then
                    strs[#strs + 1] = U.Chars(mine, 1, m)
                    m = 0
                end
            end
            b = b + 1
            if b % 8 == 0 and GetGameTimeMilliseconds() >= deadlineMs then
                return nil
            end
        end
        if m > 0 then
            strs[#strs + 1] = U.Chars(mine, 1, m)
            m = 0
        end
        return strs
    end
end

-- A list of numbers packed (MarketStoreUtils.Pack) a string at a time between looks at the deadline: nil until packed.
local function PackSteps(list, n, w)
    local per, strs, a = U.PerString(w), {}, 1
    return function(deadlineMs)
        while a <= n do
            local to = math.min(n, a + per - 1)
            strs[#strs + 1] = U.PackRange(list, a, to, w)
            a = to + 1
            if GetGameTimeMilliseconds() >= deadlineMs then
                return nil
            end
        end
        return strs
    end
end

local function GbAt(g)
    return U.NumberAt(gb, g, GB_W, GB_PER)
end

---@param p integer a place of the one item list
---@return integer|nil group
local function GpAt(p)
    local g = U.NumberAt(S.places, p, GP_W, GP_PER)
    return g ~= 0 and g or nil
end
MarketStore.GroupOfPlace = function(p) return S and GpAt(p) or nil end

-- The tables a record is written with (its trader slots, words, deal keys): the store in hand's, or, while a fill writes
-- the records of the store that will take its place, that store's (review-1, R2: the store in hand stays the saved one
-- until the fill's end).
local wTraders, wSlotOf, wWords, wWordId, wKeys, wKeyId = nil, nil, nil, nil, nil, nil
local function WriteWith(T, tSlotOf, tWordId, tKeyId)
    wTraders, wSlotOf, wWords, wWordId, wKeys, wKeyId = T.traders, tSlotOf, T.words, tWordId, T.keys, tKeyId
end
local function SlotOfTrader(id)
    local s = wSlotOf[id]
    if not s then
        s = #wTraders + 1
        wTraders[s] = id
        wSlotOf[id] = s
    end
    return s
end

local function NumberOf(list, ids, v)
    local id = ids[v]
    if not id then
        id = #list + 1
        list[id] = v
        ids[v] = id
    end
    assert(id < 90, "market store: too many words or deal keys")
    return id
end

---Point the store at the saved table: the derived parts made again (store4_probe.lua:1383-1412).
local function Derive(readMarks)
    slotOf, wordId, keyId = {}, {}, {}
    for s, id in ipairs(S.traders) do
        slotOf[id] = s
    end
    for i, w in ipairs(S.words) do
        wordId[w] = i
    end
    for i, k in ipairs(S.keys) do
        keyId[k] = i
    end
    if readMarks then
        marks, marksCount = {}, 0
        for i = 1, S.marksN or 0 do
            local g = U.NumberAt(S.marks, i, MARK_W, MARK_PER)
            if g and g > 0 and BitsAdd(marks, g) then
                marksCount = marksCount + 1
            end
        end
        BitsSize(marks, (S.n or 0) + 1)
    end
    local covered = RebuildGb()
    WriteWith(S, slotOf, wordId, keyId)
    MarketStore.Forget()
    return covered
end

---Why a saved store is not taken as it stands, or nil where it is.
---@param saved table
---@param rule table Deals.Rule's
---@return string|nil "layout" (the record's shape changed), "rule" (the deal rule's figures), "stamp" (the averages moved)
function MarketStore.SignatureWhy(saved, rule)
    if type(saved) ~= "table" or saved.v ~= U.LAYOUT then
        return "layout"
    end
    if saved.sig ~= U.Signature(rule, saved.madeStamp) then
        return "rule"
    end
    if (saved.madeStamp or 0) ~= (saved.stamp or 0) then
        return "stamp"
    end
    return nil
end

-- ---------------------------------------------------------------- the check at load (the release gate's RC2 and RC3)
-- A saved store is read only where its shape holds: every part a table of the kind written, every count a number, every
-- block a text of whole records (its head's starts in order inside it, the last record ending at its end), every byte of
-- every text inside the records' alphabet, the packed lists a whole number of figures. Byte by byte in C (string.find)
-- and a few digits a record: one pass at load, nothing kept. What fails is refused whole (MarketStore.Load).
local OUTSIDE = "[^#-Z%[%]^-}]"        -- a byte outside the alphabet: 35-125 less 92 (MarketStoreUtils)
local V90 = U.V90

---@return string|nil why a list of texts fails (nil: it holds)
local function TextsFail(t, w, name)
    if type(t) ~= "table" then
        return name .. " not a table"
    end
    local n, count = #t, 0
    for k, s in pairs(t) do
        count = count + 1
        if type(k) ~= "number" or k < 1 or k > n or k ~= floor(k) then
            return name .. ": an entry out of its list"
        end
        if type(s) ~= "string" or s == "" then
            return name .. ": an entry not a text"
        end
        if #s >= CAP_LOAD then
            return name .. ": a text of " .. CAP_LOAD .. " bytes or more"
        end
        if string.find(s, OUTSIDE) then
            return name .. ": a byte outside the safe set"
        end
        if w and #s % w ~= 0 then
            return name .. ": a text not a whole number of figures"
        end
    end
    if count ~= n then
        return name .. ": a gap in the list"
    end
    return nil
end

MarketStore.TextsFail = TextsFail     -- (the kept orders' load check: MarketOrdersActions' Orders.Why)

---@param s string a block
---@return boolean its head's records lie in order inside it, the last ending at its end
local function BlockWhole(s)
    local c = V90[byte(s, 1)]
    if not c or c < 1 or 1 + 2 * c >= #s then
        return false
    end
    local prev = 2 + 2 * c
    if DigitsAt(s, 2, 2) ~= prev then
        return false
    end
    for j = 1, c - 1 do
        local start = DigitsAt(s, 2 + 2 * j, 2)
        if start <= prev or start > #s then
            return false
        end
        prev = start
    end
    return true
end

---Why a count read from saved text fails as a size or a loop bound (the second release gate's RC-B): not a number, NaN,
---infinite, negative, not whole, or past `most`, what the saved data really holds. nil: it holds.
---@return string|nil
local function CountWhy(x, most)
    if type(x) ~= "number" or x ~= x then
        return "not a number"
    end
    if x == math.huge or x == -math.huge then
        return "not finite"
    end
    if x < 0 then
        return "negative"
    end
    if x ~= floor(x) then
        return "not a whole number"
    end
    if x > most then
        return "more than its data holds"
    end
    return nil
end

---@param saved table a saved store of this layout
---@return string|nil which check failed (nil: it is read)
local function Unreadable(saved)
    if type(saved.n) ~= "number" then
        return "its count n not a number"
    end
    for _, k in ipairs({ "marksN", "stamp", "madeStamp", "at" }) do
        local x = saved[k]
        if x ~= nil and (type(x) ~= "number" or x ~= x) then
            return "its count " .. k .. " not a number"
        end
    end
    if type(saved.sig) ~= "string" then
        return "its signature not a text"
    end
    local why = TextsFail(saved.blocks, nil, "blocks") or TextsFail(saved.places, GP_W, "places") or TextsFail(saved.marks, MARK_W, "marks")
    if why then
        return why
    end
    for b = 1, #saved.blocks do
        if not BlockWhole(saved.blocks[b]) then
            return "block " .. b .. " not a whole number of records"
        end
    end
    -- every size taken from saved text, checked against what the saved data holds before anything is made from it
    -- (the second release gate's RC-B): n (the mark bits are sized from it) against the groups the data holds, the
    -- places its map holds or the records its blocks hold, whichever is more (every group has a place or a record: the
    -- fill and the round's "save places" save n with the map; a store of records alone has no map); marksN (the marks'
    -- loop) against the marks saved; each mark (a group the bits are sized to) against the same groups
    local groupsN, recordsN = 0, 0
    for i = 1, #saved.places do
        groupsN = groupsN + #saved.places[i] / GP_W
    end
    for b = 1, #saved.blocks do
        recordsN = recordsN + BlockCount(saved.blocks[b])
    end
    if recordsN > groupsN then
        groupsN = recordsN
    end
    why = CountWhy(saved.n, groupsN)
    if why then
        return "its count n " .. why .. (why == "more than its data holds" and " (the groups of its place map and its blocks)" or "")
    end
    why = CountWhy(saved.marksN or 0, #saved.marks * MARK_PER)
    if why then
        return "its count marksN " .. why .. (why == "more than its data holds" and " (the marks saved)" or "")
    end
    for i = 1, saved.marksN or 0 do
        local g = U.NumberAt(saved.marks, i, MARK_W, MARK_PER)
        if not g then
            return "more marks counted than saved"
        end
        if g > groupsN then
            return "a mark past the groups its data holds"
        end
    end
    for _, k in ipairs({ "traders", "words", "keys" }) do
        local t = saved[k]
        if type(t) ~= "table" then
            return k .. " not a table"
        end
        local n, count = #t, 0
        for i, x in pairs(t) do
            count = count + 1
            if type(i) ~= "number" or i < 1 or i > n or (k ~= "traders" and type(x) ~= "string") or (k == "traders" and type(x) ~= "number" and type(x) ~= "string") then
                return k .. ": an entry not of its kind"
            end
        end
        if count ~= n then
            return k .. ": a gap in the list"
        end
    end
    if type(saved.names) ~= "table" then
        return "names not a table"
    end
    for key, g in pairs(saved.names) do
        if type(key) ~= "string" or type(g) ~= "number" or g < 1 or g ~= floor(g) then
            return "names: an entry not of its kind"
        end
    end
    return nil
end

---Read the saved store as a UI load finds it. A store of another layout is not read: an empty one takes its place, filled
---at the next fresh index (nothing James collected is in it: it is made from the scans, the sales and the gone listings).
---A store of this layout that fails the check at load, or whose derived parts cannot be made, is refused whole the same
---way, in one line naming the check (the release gate's RC2 and RC3): only the store's own key is written.
---@return string what was found, for the load line
function MarketStore.Load()
    local saved = Store.MarketStore()
    local why = saved == nil and "none saved yet" or MarketStore.SignatureWhy(saved, GSL.Deals.Rule())
    if why == "layout" or saved == nil then
        saved = NewSaved()
        Store.SetMarketStore(saved)
    end
    local bad = Unreadable(saved)
    local covered = 0
    if not bad then
        S = saved
        local ok, c = pcall(Derive, true)
        if ok then
            covered = c
        else
            bad = "its derived parts could not be made (" .. tostring(c) .. ")"
        end
    end
    if bad then
        GSL.Log("store: the saved store is refused whole: %s; an empty one takes its place, made again from the scans kept by gated rounds (nothing collected is touched)", bad)
        saved = NewSaved()
        Store.SetMarketStore(saved)
        S = saved
        covered = Derive(true)
        why = "unreadable"
    end
    if covered > (S.n or 0) then
        -- (a round's batch wrote records past the count it had saved, and the UI went before its end: the groups stand)
        S.n = covered
    end
    if GSL.MarketOrders then
        -- (whatever the saved orders hold, they never take the store down with them: review-1 R3)
        local ok, err = pcall(GSL.MarketOrders.Loaded, S)
        if not ok then
            S.orders = nil
            GSL.Log("store: the kept orders saved could not be read (%s): made whole again from the records in steps (nothing collected is touched)", tostring(err))
        end
    end
    MarketStore.Forget()
    MarketStore.NewNumbering()
    MarketStore.lastLoad = why or "ok"
    return MarketStore.lastLoad
end

---An empty store in hand (a layout of another shape, or none saved yet).
function MarketStore.Begin()
    S = NewSaved()
    Store.SetMarketStore(S)
    Derive(true)
    MarketStore.Forget()
    MarketStore.NewNumbering()
end

---The store let go from memory (tests: before a read-back).
function MarketStore.Release()
    S = nil
    first, gb, slotOf, wordId, keyId, marks, marksCount = {}, {}, {}, {}, {}, {}, 0
    MarketStore.Forget()
end

---@return boolean the store in hand is read as it stands (its signature the deal rule's and the averages')
function MarketStore.Accepted()
    return S ~= nil and MarketStore.SignatureWhy(S, GSL.Deals.Rule()) == nil
end

---The averages every record was worked from changed for every item (the sales renumbered or forgotten: Query.RebuildStats):
---the averages' stamp moves, so the store's signature differs until the next fill.
---@param why string
function MarketStore.AveragesMoved(why)
    if not S then
        return
    end
    S.stamp = (S.stamp or 0) + 1
    GSL.Log("store: the averages changed for every item (%s): every record is marked and re-worked by the whole pass", tostring(why))
    MarketStore.MarkAll("the averages moved")
end

-- ---------------------------------------------------------------- reading one field of one group (store4_probe.lua:412-480)
local cacheG, cacheBlock, cacheN = nil, nil, 0
local cachePos = {}
local dealCacheForget = nil
-- What tells one numbering of the groups from another (release (b): a reading's rows name their groups by number, which
-- mean nothing after a renumbering or in another store): Finder.IndexToken's, a reading's summary.token.
local token = {}
---@return table
function MarketStore.Token()
    return token
end
function MarketStore.Forget()
    cacheG, cacheBlock, cacheN = nil, nil, 0
    if dealCacheForget then
        dealCacheForget()
    end
end
-- A record's count of levels, as a loop's bound: 0 to 89 (one digit's worth). A damaged one throws, under the readers'
-- guard, rather than bound a loop by what the text says (the release gate, RC4: every loop of the codec ends by a bound
-- of its own: a digit count, a block's length, a figure's exponent).
local function LevelsN(n)
    n = n or 0
    if type(n) ~= "number" or n < 0 or n > 89 or n ~= floor(n) then
        error("market store: a bad count of levels")
    end
    return n
end

local function Locate(g, want)
    if g ~= cacheG then
        cacheG, cacheBlock, cacheN = g, nil, 0
        local b = GbAt(g)
        if not b then
            return nil
        end
        local block = S.blocks[b]
        local i, e = RecordSpan(block, g - first[b])
        if e - i <= 1 then
            return nil
        end
        cacheBlock, cacheN = block, 1
        cachePos[1] = i
    end
    local block = cacheBlock
    if not block then
        return nil
    end
    while cacheN < want do
        local i = cachePos[cacheN]
        if cacheN == LEVELS_NO then
            local n
            n, i = GetAt(block, i)
            for _ = 1, 4 * LevelsN(n) do
                i = SkipAt(block, i)
            end
        else
            i = SkipAt(block, i)
        end
        cacheN = cacheN + 1
        cachePos[cacheN] = i
    end
    return block, cachePos[want]
end

---@param g integer
---@return boolean the group has a record (an item with a listing when it was last worked)
local function HasRecord(g)
    local b = S and GbAt(g)
    if not b then
        return false
    end
    local i, e = RecordSpan(S.blocks[b], g - first[b])
    return e - i > 1
end
MarketStore.HasRecord = HasRecord

---One figure of a level of gear (rankEst 1, rankTsc 2, rankBasis 3), nothing made.
---@param g integer
---@param rank integer
---@param which integer
function MarketStore.FieldLevel(g, rank, which)
    local block, i = Locate(g, LEVELS_NO)
    if not block then
        return nil
    end
    local n
    n, i = GetAt(block, i)
    for _ = 1, LevelsN(n) do
        local r
        r, i = GetAt(block, i)
        if r == rank then
            for _ = 1, which - 1 do
                i = SkipAt(block, i)
            end
            return (GetAt(block, i))
        end
        for _ = 1, 3 do
            i = SkipAt(block, i)
        end
    end
    return nil
end

---Every level's figures of a group: { [rank] = { est, tsc, basis } } (tests and accounts: a table made).
function MarketStore.Levels(g)
    local block, i = Locate(g, LEVELS_NO)
    if not block then
        return nil
    end
    local n
    n, i = GetAt(block, i)
    local t = {}
    for _ = 1, LevelsN(n) do
        local r, e, ts, bs
        r, i = GetAt(block, i)
        e, i = GetAt(block, i)
        ts, i = GetAt(block, i)
        bs, i = GetAt(block, i)
        t[r] = { e, ts, bs }
    end
    return t
end

---One figure of a group as the index holds it: a number or a text as it stands, a trader as its id, the deal row as a
---table made anew (its trader as its id). Nothing else is made.
---@param g integer
---@param f string a field of MarketStoreUtils.FIELDS other than "levels"
function MarketStore.Field(g, f)
    if not S then
        return nil
    end
    local block, i = Locate(g, FIELDNO[f])
    if not block then
        return nil
    end
    local k = KIND[f]
    local v = GetAt(block, i, S.keys)
    if v == nil then
        return nil
    end
    if k == "trader" then
        return S.traders[v]
    elseif k == "text" then
        return Store.Dict()[v]
    elseif k == "word" then
        return S.words[v]
    elseif k == "deal" then
        if v.trader then
            v.trader = S.traders[v.trader]
        end
        return v
    elseif k == "levels" then
        return MarketStore.Levels(g)
    end
    return v
end

-- ---------------------------------------------------------------- writing records (store4_probe.lua:304-345, 482-556)
local RANKS = {}
local DEALKEYS = {}
local Put, PutByte, PutDigits = U.Put, U.PutByte, U.PutDigits
local writing = nil      -- the source of the records being written: { src, levels, textPlace, rivalPlace }

-- A figure that is not finite (an infinite or a NaN) is written as none: MarketStoreUtils.Put refuses one (the release
-- gate, RC4). Where one comes from in today's data: TSC's text figures are read digit by digit (FinderUtils' NumberField),
-- so a field of 309 digits or more is past the largest double and reads as infinite, and that figure goes into the
-- levels, TSC's lowest and the figures made from them. Every caller of Put below hands its figure through this.
local HUGE = math.huge
local function Finite(v)
    if type(v) == "number" and (v ~= v or v == HUGE or v == -HUGE) then
        return nil
    end
    return v
end

local function PutDeal(row)
    -- the deal row as it stands, its keys in the order of their numbers, its trader as a slot: no copy of the row
    local n = 0
    for k in pairs(row) do
        n = n + 1
        DEALKEYS[n] = NumberOf(wKeys, wKeyId, k)
    end
    for x = #DEALKEYS, n + 1, -1 do
        DEALKEYS[x] = nil
    end
    table.sort(DEALKEYS)
    U.PutTableHead(n)
    for x = 1, n do
        local k = wKeys[DEALKEYS[x]]
        PutDigits(DEALKEYS[x], 1)
        local v = row[k]
        if k == "trader" and v then
            Put(SlotOfTrader(v))
        else
            Put(Finite(v))
        end
    end
end

---The levels of gear of each item of a source: [item] = { [rank] = true }, made once a write (store4_probe.lua:322-333).
local function LevelsOf(src)
    local RANK_SPAN = GSL.Finder.RANK_SPAN
    local byItem = {}
    for _, name in ipairs({ "rankEst", "rankTsc", "rankBasis" }) do
        for slot in pairs(src[name] or EMPTY) do
            local of = floor(slot / RANK_SPAN)
            local l = byItem[of]
            if not l then
                l = {}
                byItem[of] = l
            end
            l[slot - of * RANK_SPAN] = true
        end
    end
    return byItem
end

-- The same, in steps over the index's levels (a fill's: some 40,000 slots at the owner's scale, 15-20 ms on a console in
-- one go): nil until made, then the table. A look at the deadline every 200 slots.
local function LevelsSteps(src)
    local RANK_SPAN = GSL.Finder.RANK_SPAN
    local names, byItem, which, key, n = { "rankEst", "rankTsc", "rankBasis" }, {}, 1, nil, 0
    return function(deadlineMs)
        while which <= 3 do
            local t = src[names[which]] or EMPTY
            while true do
                local slot = next(t, key)
                if slot == nil then
                    break
                end
                key = slot
                local of = floor(slot / RANK_SPAN)
                local l = byItem[of]
                if not l then
                    l = {}
                    byItem[of] = l
                end
                l[slot - of * RANK_SPAN] = true
                n = n + 1
                if n >= 200 then
                    n = 0
                    if GetGameTimeMilliseconds() >= deadlineMs then
                        return nil
                    end
                end
            end
            which, key = which + 1, nil
        end
        return byItem
    end
end

local function PutRecord(src, item)
    local w = writing
    for _, f in ipairs(FIELDS) do
        local k = KIND[f]
        if k == nil then
            Put(Finite(src[f] and src[f][item]))
        elseif k == "trader" then
            local v = src[f] and src[f][item]
            Put(v and SlotOfTrader(v) or nil)
        elseif k == "text" then
            local v = src[f] and src[f][item]
            Put(v and w.placeOf(f, item, v) or nil)
        elseif k == "word" then
            local v = src[f] and src[f][item]
            if v == nil then
                Put(nil)
            else
                Put(NumberOf(wWords, wWordId, v))
            end
        elseif k == "levels" then
            local RANK_SPAN = GSL.Finder.RANK_SPAN
            local base = item * RANK_SPAN
            local n = 0
            for r in pairs(w.levels[item] or EMPTY) do
                n = n + 1
                RANKS[n] = r
            end
            for x = #RANKS, n + 1, -1 do
                RANKS[x] = nil
            end
            table.sort(RANKS)
            Put(n)
            for x = 1, n do
                local r = RANKS[x]
                Put(r)
                Put(Finite(src.rankEst and src.rankEst[base + r]))
                Put(Finite(src.rankTsc and src.rankTsc[base + r]))
                Put(Finite(src.rankBasis and src.rankBasis[base + r]))
            end
        elseif k == "deal" then
            local row = src.deal and src.deal[item]
            if row then
                PutDeal(row)
            else
                Put(nil)
            end
        end
    end
end
MarketStore.PutRecordForTests = function(src, item, placeOf)
    writing = { src = src, levels = LevelsOf(src), placeOf = placeOf }
    PutRecord(src, item)
    writing = nil
end

-- the records of a write streamed into the buffer, a block cut whenever the next would pass CAP (or 89 records)
local RS, RE, OUT, KEEP = {}, {}, {}, {}
local K, pendFirst = 0, 0
local newBlocks, newFirst = nil, nil
local made = 0
local CAP = U.CAP
local buf = U.buf
local function Flush()
    if K == 0 then
        return
    end
    local m = 1
    OUT[1] = B90[K]
    local pos = 2 + 2 * K
    for k = 1, K do
        OUT[m + 1] = B90[floor(pos / 90)]
        OUT[m + 2] = B90[pos % 90]
        m = m + 2
        pos = pos + (RE[k] - RS[k])
    end
    for k = 1, K do
        for i = RS[k], RE[k] - 1 do
            m = m + 1
            OUT[m] = buf[i]
        end
    end
    assert(m < CAP, "market store: a block at or past the cap")
    newBlocks[#newBlocks + 1] = U.Chars(OUT, 1, m)       -- (200 values a call at most: the release gate's S2)
    newFirst[#newBlocks] = pendFirst
    made = made + 1
    K = 0
    U.SetLen(0)
end
local function EndRecord(g, start)
    -- the record of group g has just been written at buf[start..len]
    local bn = U.Len()
    local len = bn + 1 - start
    assert(1 + 2 + len < CAP, "market store: a record longer than a block")
    if K > 0 and (1 + 2 * (K + 1) + (start - 1) + len >= CAP or K + 1 > 89) then
        -- the records before it make a block; this one moves to the buffer's front
        local nk = 0
        for i = start, bn do
            nk = nk + 1
            KEEP[nk] = buf[i]
        end
        U.SetLen(start - 1)
        Flush()
        for i = 1, nk do
            buf[i] = KEEP[i]
        end
        U.SetLen(nk)
        start = 1
    end
    if K == 0 then
        pendFirst = g
    end
    K = K + 1
    RS[K] = start
    RE[K] = U.Len() + 1
end

---Write the records of `groups` from a source (the index, or a round's scratch): each group in `inBatch` takes its record
---from the source (an empty one where it counts no listing), every other group of a block written keeps its bytes, and
---blocks no group of the list falls in are kept as they are (the same strings). Groups past the last are appended.
---As steps (the release gate's RC5: a step is a frame on the console): a look at the deadline every WRITE_RUN records;
---the new blocks and their group -> block lists are made aside and put in place in one frame at the end, so a reader
---between two steps reads the blocks as they stood. Ends (returns "gone") where the store in hand was replaced meanwhile.
---@param groups integer[] rising or not
---@param src table the index or a scratch, by group number
---@param inBatch table<integer, boolean>
---@param placeOf fun(field: string, g: integer, text: string): integer|nil a text's place in the one item list
---@return fun(deadlineMs: number): boolean|string step true when written ("gone": the store was replaced, nothing written)
local WRITE_RUN = 10            -- records written between two looks at the frame's deadline
local function WriteGroupsSteps(groups, src, inBatch, placeOf)
    local S0 = S
    local blocks = S.blocks
    local lastG = #blocks > 0 and (first[#blocks] + BlockCount(blocks[#blocks]) - 1) or 0
    local affected, maxG = {}, 0
    for _, g in ipairs(groups) do
        if g <= lastG then
            affected[GbAt(g)] = true
        end
        if g > maxG then
            maxG = g
        end
    end
    local myBlocks, myFirst = {}, {}
    local mine = { src = src, levels = LevelsOf(src), placeOf = placeOf }
    local b, g, tailG, phase = 1, nil, lastG + 1, "blocks"
    local gbStep, gbStrs = nil, nil
    local function AddGroup(g1, old, oldFirst)
        local start = U.Len() + 1
        if inBatch[g1] then
            if src.count[g1] and src.count[g1] > 0 then
                PutRecord(src, g1)
            else
                PutByte(B90[U.T_NIL])
            end
        elseif old then
            local i, e = RecordSpan(old, g1 - oldFirst)
            for x = i, e - 1 do
                PutByte(byte(old, x))
            end
        else
            PutByte(B90[U.T_NIL])
        end
        EndRecord(g1, start)
    end
    local started = false
    return function(deadlineMs)
        if S ~= S0 then
            newBlocks, newFirst, writing = nil, nil, nil
            K = 0
            U.SetLen(0)
            return "gone"
        end
        -- (the writer's buffer and its block in the making are this job's from its first step to its last: the queue runs
        -- one job at a time, and no event writes a record)
        newBlocks, newFirst, writing = myBlocks, myFirst, mine
        if not started then
            started = true
            K, made = 0, 0
            U.SetLen(0)
        end
        local n = 0
        while phase == "blocks" do
            if b > #blocks then
                phase = "tail"
                break
            end
            local old, f = blocks[b], first[b]
            if affected[b] then
                g = g or f
                local last = f + BlockCount(old) - 1
                while g <= last do
                    AddGroup(g, old, f)
                    g = g + 1
                    n = n + 1
                    if n >= WRITE_RUN then
                        n = 0
                        if GetGameTimeMilliseconds() >= deadlineMs then
                            newBlocks, newFirst, writing = nil, nil, nil
                            return false
                        end
                    end
                end
                g = nil
            else
                Flush()
                myBlocks[#myBlocks + 1] = old
                myFirst[#myBlocks] = f
            end
            b = b + 1
        end
        while phase == "tail" do
            if tailG > maxG then
                Flush()
                phase = "gb"
                break
            end
            AddGroup(tailG, nil, nil)
            tailG = tailG + 1
            n = n + 1
            if n >= WRITE_RUN then
                n = 0
                if GetGameTimeMilliseconds() >= deadlineMs then
                    newBlocks, newFirst, writing = nil, nil, nil
                    return false
                end
            end
        end
        newBlocks, newFirst, writing = nil, nil, nil
        if phase == "gb" then
            gbStep = gbStep or GbSteps(myBlocks)
            gbStrs = gbStep(deadlineMs)
            if not gbStrs then
                return false
            end
            -- in place, in one frame: the blocks, their first groups, the group -> block lists
            S.blocks, first, gb = myBlocks, myFirst, gbStrs
            MarketStore.Forget()
            phase = "done"
        end
        return true
    end
end

---The same, in one go (tests; a round's empty groups where few).
---@return integer blocks made
local function WriteGroups(groups, src, inBatch, placeOf)
    local step = WriteGroupsSteps(groups, src, inBatch, placeOf)
    while step(GetGameTimeMilliseconds() + 1e9) == false do
    end
    return made
end

---Renumbering (the design's 2.8, release (b)): after a whole pass that found more than an eighth of the groups empty, the
---groups with a record are numbered again from 1 in their order, the empty ones dropped; the records copied as they are
---(their bytes), the place map and the gear names' groups mapped, marks made meanwhile mapped, all put in place in one
---frame; the kept orders made whole again after it. In steps, a look at the deadline every WRITE_RUN records and every
---256 numbers. (In (a') every fill numbers the groups as the index numbers its items: no renumbering is needed there.)
---@return fun(deadlineMs: number): boolean|string step true when done ("gone": the store was replaced)
function MarketStore.RenumberSteps()
    local S0 = S
    local nOld = S.n
    local newOf, m = {}, 0
    local blocks = S.blocks
    local myBlocks, myFirst = {}, {}
    local phase, g, b, j = "map", 1, 1, 1
    local newPlaces, newNames, nameKey, gbStep = {}, {}, nil, nil
    local R = {}
    return function(deadlineMs)
        if S ~= S0 then
            newBlocks, newFirst = nil, nil
            K = 0
            U.SetLen(0)
            return "gone"
        end
        local n = 0
        if phase == "map" then
            while g <= nOld do
                if HasRecord(g) then
                    m = m + 1
                    newOf[g] = m
                else
                    newOf[g] = 0
                end
                g, n = g + 1, n + 1
                if n % 256 == 0 and GetGameTimeMilliseconds() >= deadlineMs then
                    return false
                end
            end
            if (nOld - m) * 8 <= nOld then
                return "not due"        -- (an eighth or fewer empty: the numbers stand)
            end
            phase, b, j = "records", 1, 1
            K, made = 0, 0
            U.SetLen(0)
        end
        if phase == "records" then
            newBlocks, newFirst = myBlocks, myFirst
            while b <= #blocks do
                local old, f = blocks[b], first[b]
                local count = BlockCount(old)
                while j <= count do
                    local ng = newOf[f + j - 1]
                    if ng and ng > 0 then
                        local start = U.Len() + 1
                        local i, e = RecordSpan(old, j - 1)
                        for x = i, e - 1 do
                            PutByte(byte(old, x))
                        end
                        EndRecord(ng, start)
                    end
                    j, n = j + 1, n + 1
                    if n >= WRITE_RUN then
                        n = 0
                        if GetGameTimeMilliseconds() >= deadlineMs then
                            newBlocks, newFirst = nil, nil
                            return false
                        end
                    end
                end
                b, j = b + 1, 1
            end
            Flush()
            newBlocks, newFirst = nil, nil
            phase, j = "places", 1
        end
        if phase == "places" then
            local strs = S.places
            while j <= #strs do
                local str = strs[j]
                local c = floor(#str / GP_W)
                for i = 1, c do
                    R[i] = newOf[DigitsAt(str, (i - 1) * GP_W + 1, GP_W)] or 0
                end
                newPlaces[j] = U.PackRange(R, 1, c, GP_W)
                j = j + 1
                if GetGameTimeMilliseconds() >= deadlineMs then
                    return false
                end
            end
            phase = "names"
        end
        if phase == "names" then
            while true do
                local key, g1 = next(S.names, nameKey)
                if key == nil then
                    break
                end
                nameKey = key
                local ng = newOf[g1]
                if ng and ng > 0 then
                    newNames[key] = ng
                end
                n = n + 1
                if n % 256 == 0 and GetGameTimeMilliseconds() >= deadlineMs then
                    return false
                end
            end
            phase = "gb"
        end
        gbStep = gbStep or GbSteps(myBlocks)
        local gbStrs = gbStep(deadlineMs)
        if not gbStrs then
            return false
        end
        -- in place, in one frame: the marks made meanwhile mapped, the blocks, their lists, the place map, the names
        local list = BitsList(marks, {})
        marks, marksCount = {}, 0
        for _, og in ipairs(list) do
            local ng = newOf[og]
            if ng and ng > 0 and BitsAdd(marks, ng) then
                marksCount = marksCount + 1
            end
        end
        BitsSize(marks, m + 1)
        S.blocks, first, gb, S.places, S.names, S.n = myBlocks, myFirst, gbStrs, newPlaces, newNames, m
        S.orders = nil
        MarketStore.Forget()
        MarketStore.NewNumbering()
        MarketStore.SaveMarks()
        GSL.Log("store: groups numbered again after the whole pass: %d -> %d (%d empty group(s) dropped); the kept orders are made whole again", nOld, m, nOld - m)
        return true
    end
end

---Tests: every item of an index written as a record, group = item (the codec and the blocks alone; no place map).
---@param h table the index
function MarketStore.WriteRecordsForTests(h)
    local list, inBatch = {}, {}
    for g = 1, h.n do
        list[g] = g
        inBatch[g] = true
    end
    WriteGroups(list, h, inBatch, function(_f, _g, text)
        return Store.PlaceOf(text, StoreUtils.ItemNumbers(text))
    end)
    S.n, S.at = h.n, h.at
end

-- ---------------------------------------------------------------- marks
-- A set of group numbers whose records an event may have made wrong; worked by a round (below) or cleared by a fill.
-- An event names what it touched by place (a scan's listing names its item by its place in the one item list) or by
-- text (a sale names its item's text): a place is marked at once (place -> group, constant time); a text waits in
-- `textMarks` until a walk of the one item list finds its place (at a round's start, a fill's end, the marks' saving),
-- since finding one place by its text would make the item list's lookup (1.7-1.9 MB est. on the console) for one mark.
-- While the index is being built and filled from, every place and text marked is also kept apart (`heldPlaces`): the
-- fill numbers the groups anew, so a group number marked then would name another group afterwards (verify-4, FOR THE
-- BUILDER 1); after the fill they are marked again by place and text in the new numbering.
local textMarks = {}        -- [text] = true
local finishing = nil       -- a fill whose new store is in place and whose kept marks are still being re-applied (review-3, F1)
local roundGroupOf = nil    -- the place -> group map of a round under way, which a place freed meanwhile leaves (review-3, F2)
local heldPlaces = nil      -- the places marked (bits) while a building and its fill are under way; nil otherwise
local heldAll = false       -- a mark-all came while a building and its fill were under way

---@param g integer
local batchMarks = nil              -- groups marked while a round's batch is under way: not cleared by its end (review-1, S3)
-- The whole pass under way (below, "The 6-hour pass"): why it runs; when it began; and the groups an event marked since
-- it began (`events`). The pass sets every bit of the one mark set, so a mark alone no longer says an event touched the
-- group: a listing bought or found gone while the pass ran kept its row and its deal on the Market until the pass's
-- round reached its group (review-9 F2).
local pass = { why = nil, events = nil, beganMs = nil, rounds = 0 }
local function MarkGroup(g)
    if BitsAdd(marks, g) then
        marksCount = marksCount + 1
    end
    if batchMarks then
        batchMarks[g] = true
    end
    if pass.why then
        pass.events = pass.events or {}
        pass.events[g] = true
    end
end

MarketStore.MarkGroup = MarkGroup

---@param p integer a place of the one item list
local function MarkPlace(p)
    local g = S and GpAt(p)
    if g then
        MarkGroup(g)
    end
    if heldPlaces then
        BitsAdd(heldPlaces, p)
    end
end
MarketStore.MarkPlace = MarkPlace

---@param text string an item's text
function MarketStore.MarkText(text)
    if type(text) == "string" and text ~= "" then
        textMarks[text] = true
    end
end

---The texts marked, found by one walk of the one item list (and gear of a name the store holds by its name).
local function ResolveTexts()
    if not S or next(textMarks) == nil then
        return
    end
    local dict = Store.Dict()
    for p = 1, #dict do
        local t = dict[p]
        if textMarks[t] then
            if heldPlaces then
                BitsAdd(heldPlaces, p)      -- (kept through the fill as well: review-2, S1)
            end
            local g = GpAt(p)
            if g then
                MarkGroup(g)
                textMarks[t] = nil
            end
        end
    end
    -- a kind the store has not met, of gear of a name it holds: that name's group
    for t in pairs(textMarks) do
        local key = GSL.Finder.GearKeyOf(t)
        local g = key and S.names[key]
        if g then
            MarkGroup(g)
        end
    end
    -- (a text with no group is new to the store: a round's group pass meets it, where it is listed)
    textMarks = {}
end
MarketStore.ResolveTexts = ResolveTexts

---@return integer[] the groups marked, ascending (tests; a walk of the marks)
function MarketStore.MarkedList()
    return BitsList(marks, {})
end

---@param text string
---@return boolean a text is marked and waits for its round to find its group (a tooltip's read of it walks the scans)
function MarketStore.TextWaits(text)
    return textMarks[text] ~= nil
end

---@param g integer
---@return boolean the group is marked by an event: one touched it and its round has not run yet. (While a whole pass
---runs every group's bit is set: the groups an event marked since the pass began are told by `pass.events`.)
function MarketStore.IsMarked(g)
    return BitsHas(marks, g) and (pass.why == nil or (pass.events ~= nil and pass.events[g] == true))
end

---@return integer groups marked
function MarketStore.Marks()
    return marksCount
end

---@return boolean every record is marked (a mark-all event since the last fill: verify-4, FOR THE BUILDER 4)
function MarketStore.AllMarked()
    return S ~= nil and S.all == true
end

---Every group's records may be wrong (Gone's records changed by other hands; the averages moved): in release (a') one
---flag, saved, and no round: the records read as they stand until the next fill, which replaces every one. (A round of
---every group is a whole pass, which (a') does not run: the design's 5.3, its path 3.)
---@param why string
function MarketStore.MarkAll(why)
    if not S or S.n == 0 then
        return
    end
    if heldPlaces then
        heldAll = true
    end
    if not S.all then
        S.all = true
    end
    -- (release (b): no index is built any more; every record is re-worked by the whole pass, gated per batch, the records
    -- shown as they stand meanwhile: the design's 2.3 and 4.4)
    if not MarketStore.PassWhy() then
        MarketStore.WholePass(why)
    end
end

---Every scan forgotten: no item has a listing, so no record stands. The records are emptied (the store is derived data:
---nothing collected is in it); its averages' stamp stays.
function MarketStore.Emptied()
    if not S then
        return
    end
    local stamp = S.stamp or 0
    S = NewSaved()
    S.stamp, S.madeStamp = stamp, stamp
    S.sig = U.Signature(GSL.Deals.Rule(), stamp)
    Store.SetMarketStore(S)
    textMarks = {}
    Derive(true)
    MarketStore.Forget()
    MarketStore.NewNumbering()
    if heldPlaces then
        heldPlaces = {}
        BitsSize(heldPlaces, #Store.Dict() + 1)
    end
    GSL.Log("store: every scan forgotten: its records emptied")
end

---The marks written into the saved table (3 digits a group, in strings under CAP): at a round's end, a fill's end and as
---the UI goes. Texts marked are found first.
function MarketStore.SaveMarks()
    if not S then
        return
    end
    ResolveTexts()
    local list = BitsList(marks, {})
    S.marks, S.marksN = U.Pack(list, #list, MARK_W), #list
end

-- The marks saved as they stand, the texts marked left to the next walk (a job's step: the walk is its own steps).
local function SaveMarksNow()
    if not S then
        return
    end
    local list = BitsList(marks, {})
    S.marks, S.marksN = U.Pack(list, #list, MARK_W), #list
end

-- Each number of a set of bits, ascending, handed to fn, 32 numbers of the set (768 members) between two looks at the
-- deadline: returns a step, true once every one is handed. A member added meanwhile below the walk waits for the next.
local function BitsWalkSteps(w, fn)
    local k = 1
    return function(deadlineMs)
        while k <= #w do
            local x = w[k]
            if x > 0 then
                local base = (k - 1) * BITS
                for b = 0, BITS - 1 do
                    if x % 2 == 1 then
                        fn(base + b + 1)
                        x = x - 1
                    end
                    x = x / 2
                    if x == 0 then
                        break
                    end
                end
            end
            k = k + 1
            if k % 32 == 0 and GetGameTimeMilliseconds() >= deadlineMs then
                return false
            end
        end
        return true
    end
end

-- The marks saved in steps: listed by the bits, then packed a string at a time; saved in the frame the packing ends.
local function SaveMarksSteps()
    local list, listStep, packStep = {}, nil, nil
    listStep = BitsWalkSteps(marks, function(g)
        list[#list + 1] = g
    end)
    return function(deadlineMs)
        if not S then
            return true
        end
        if listStep then
            if not listStep(deadlineMs) then
                return false
            end
            listStep = nil
            packStep = PackSteps(list, #list, MARK_W)
            return false
        end
        local strs = packStep(deadlineMs)
        if not strs then
            return false
        end
        S.marks, S.marksN = strs, #list
        return true
    end
end

-- The texts marked found by a walk of the one item list in steps (the release gate's RC5: one walk of 29,400 places is
-- 65 ms on the console): those marked when it begins; those marked meanwhile wait for the next walk. Call until true.
local function ResolveSteps()
    local resolving = textMarks
    textMarks = {}
    -- (the store's first walk after an update from 0.54.x marks the groups of companion gear too: COMPANION_RULE)
    local companions = CompanionsDue()
    local companionsMarked = 0
    local any = next(resolving) ~= nil or companions
    local at = 1
    return function(deadlineMs)
        if not any or not S then
            return true
        end
        local dict = Store.Dict()
        local n = #dict
        while at <= n do
            local to = math.min(n, at + 99)
            for p = at, to do
                local t = dict[p]
                if t and resolving[t] then
                    if heldPlaces then
                        BitsAdd(heldPlaces, p)
                    end
                    local g = GpAt(p)
                    if g then
                        MarkGroup(g)
                        resolving[t] = nil
                    end
                end
                if companions and t then
                    -- (by the game's answer saved, a look-up: the game is asked nothing)
                    local itemId = StoreUtils.ItemNumbers(t)
                    local g = itemId and GSL.Answers.Companion(itemId) == true and GpAt(p)
                    if g then
                        MarkGroup(g)
                        companionsMarked = companionsMarked + 1
                    end
                end
            end
            at = to + 1
            if GetGameTimeMilliseconds() >= deadlineMs then
                return false
            end
        end
        for t in pairs(resolving) do
            local key = GSL.Finder.GearKeyOf(t)
            local g = key and S.names[key]
            if g then
                MarkGroup(g)
            else
                -- A text whose place has no group (new to the store, or listed again after its last listing went and its
                -- place left its group) waits for the next round of every mark, whose group pass gives it one where it is
                -- listed. Dropped here, such an item never came back into the Market until a whole pass: a listing bought
                -- and put up again stayed out of its rows (buy.lua B2, release (b)).
                textMarks[t] = true
            end
        end
        if companions and CompanionsDue() then
            S.cq = COMPANION_RULE
            GSL.Log("store: the groups of companion gear marked, %d of %d group(s) (worked out before the companion rule, gsl-tsc: by TSC's Item Avg); the next round works them anew, every other record stands",
                companionsMarked, S.n or 0)
        end
        any = false
        return true
    end
end

---The Market's index began to be built from nothing: what is marked from here on is kept through the fill that follows it.
function MarketStore.BuildBegan()
    heldPlaces, heldAll = {}, false
    BitsSize(heldPlaces, #Store.Dict() + 1)
end

---The building ended with no fill to follow (let go, or no store): what was marked stands as it is.
function MarketStore.BuildEnded()
    -- a place kept with no group goes back to the texts marked (a new kind of a gear name the store holds marks that
    -- name's group at the next walk: review-2, S2)
    if heldPlaces and S then
        local dict = Store.Dict()
        for _, p in ipairs(BitsList(heldPlaces, {})) do
            local t = dict[p]
            if not GpAt(p) and type(t) == "string" and t ~= "" then
                textMarks[t] = true
            end
        end
    end
    heldPlaces = nil
end

-- ---------------------------------------------------------------- the fill by encoding an index, and the field check
-- (store4_probe.lua:1845-1870, EncodeIndex; the design's 5.1.3.) After each building of today's index from nothing: first
-- the field check (the store as it stood against the new index), then every record replaced by the index's. The groups
-- are numbered as the index numbers its items. The text -> place map is made by one walk of the one item list against
-- the index's byText: no lookup of the item list is made or kept for it.
-- (The release gate's RC5: a step is a frame on his console, and at 100 records and 200 items a look the fill's steps
-- were 20 and 55 ms there, its end 90-150: the runs are a tenth of that, the walks of the item list look every 100
-- places, and the end is made in steps of its own.)
local FILL_RUN = 10                 -- groups written between two looks at the frame's deadline
local CHECK_RUN = 20                -- items checked between two looks
local PLACE_RUN = 100               -- places of the one item list walked between two looks
-- The figures that change only with listings: compared, and the line's main count (a group differing in one of them is an
-- event the store missed). The deal's figures: counted apart (the bound on judgings makes them differ by design). The
-- rival's five: counted apart too (the release gate, RC6): the rival is picked by margins against est, the levels'
-- figures and TSC's lows (FinderActions' rival), which the clock (sales leaving the stretch, age weights) and TSC's table
-- move with no event, so a difference there after hours away is no fault. The rest move with the clock or TSC: not
-- compared.
local COMPARED = { count = true, units = true, total = true, lo = true, loStack = true, loAt = true, loEnds = true, soonest = true, text = true, kinds = true }
local MOVED = { rival = true, rivalStack = true, rivalAt = true, rivalEnds = true, rivalKind = true }
local APART = { why = true, wait = true, deal = true }
local SOONEST_NO = FIELDNO.soonest
local fieldSame = {}

---The places of the index's texts, by one walk of the one item list: [place] = item (or false), and the place of each item's
---`text` and `rivalKind`.
local function PlacesOfIndex(h, from, to, work)
    local dict = Store.Dict()
    local byText, text, rivalKind = h.byText, h.text, h.rivalKind
    for p = from, to do
        local t = dict[p]
        local item = type(t) == "string" and t ~= "" and byText[t] or nil
        work.groupOf[p] = item or 0
        if item then
            if text[item] == t then
                work.textPlace[item] = p
            end
            if rivalKind and rivalKind[item] == t then
                work.rivalPlace[item] = p
            end
        end
    end
end

---One item of the index checked against its group in the store (the store's numbering): r's counts moved.
local function CheckItem(r, h, item, g, work)
    if BitsHas(marks, g) then
        r.marked = r.marked + 1
        return
    end
    local b = GbAt(g)
    if not b then
        r.new = r.new + 1
        return
    end
    local block = S.blocks[b]
    local i, e = RecordSpan(block, g - first[b])
    local storeEmpty = e - i <= 1
    local indexEmpty = not (h.count[item] and h.count[item] > 0)
    if storeEmpty or indexEmpty then
        r.compared = r.compared + 1
        if storeEmpty ~= indexEmpty then
            r.differ = r.differ + 1
            r.byField.count = (r.byField.count or 0) + 1
            r.first = r.first or tostring(h.text[item])
        end
        return
    end
    U.SetLen(0)
    PutRecord(h, item)
    local ia, is = 1, i
    local soonest = nil
    for fi = 1, LEVELS_NO - 1 do
        local na, ns = U.SkipBuf(ia), SkipAt(block, is)
        local f = FIELDS[fi]
        if COMPARED[f] or APART[f] or MOVED[f] then
            local alike = na - ia == ns - is
            if alike then
                for x = 0, na - ia - 1 do
                    if buf[ia + x] ~= byte(block, is + x) then
                        alike = false
                        break
                    end
                end
            end
            fieldSame[fi] = alike
        end
        if fi == SOONEST_NO then
            soonest = (GetAt(block, is))
        end
        ia, is = na, ns
    end
    U.SetLen(0)
    if type(soonest) == "number" and soonest <= h.at then
        r.ended = r.ended + 1
        return
    end
    r.compared = r.compared + 1
    local any, moved = false, false
    for fi = 1, LEVELS_NO - 1 do
        local f = FIELDS[fi]
        if not fieldSame[fi] then
            if COMPARED[f] then
                any = true
                r.byField[f] = (r.byField[f] or 0) + 1
            elseif MOVED[f] then
                moved = true
                r.movedBy[f] = (r.movedBy[f] or 0) + 1
            elseif APART[f] then
                r.apart[f] = (r.apart[f] or 0) + 1
            end
        end
    end
    if any then
        r.differ = r.differ + 1
        r.first = r.first or tostring(h.text[item])
    end
    if moved then
        r.moved = r.moved + 1
    end
end

local function CheckLine(r, h)
    if r.empty then
        return GSL.Fmt("store check: after the index was built at %s: the store was empty (no fill before this one): nothing compared", tostring(h.at))
    end
    if r.allMarked then
        return GSL.Fmt("store check: after the index was built at %s: every record was marked (a change of every item since the last fill): nothing compared", tostring(h.at))
    end
    local parts, movedParts = {}, {}
    for _, f in ipairs(FIELDS) do
        if r.byField[f] then
            parts[#parts + 1] = f .. " " .. r.byField[f]
        end
        if r.movedBy[f] then
            movedParts[#movedParts + 1] = f .. " " .. r.movedBy[f]
        end
    end
    return GSL.Fmt("store check: after the index was built at %s: %d group(s) compared (unmarked, no listing ended since last worked); %d differ in listing figures (%s%s); rival figures apart (they move with the clock and TSC): %d (%s); deal figures apart: why %d, wait %d, deal %d; %d marked, %d with a listing ended and %d new to the store, not compared; the pool %s -> %s MB",
        tostring(h.at), r.compared, r.differ, #parts > 0 and table.concat(parts, ", ") or "none", r.first and ("; first: " .. r.first) or "",
        r.moved, #movedParts > 0 and table.concat(movedParts, ", ") or "none",
        r.apart.why or 0, r.apart.wait or 0, r.apart.deal or 0, r.marked, r.ended, r.new,
        r.poolBefore and string.format("%.2f", r.poolBefore) or "?", GSL.PoolMb() and string.format("%.2f", GSL.PoolMb()) or "?")
end

---The fill (and the check before it) as steps: call until it returns true.
---@param h table the index, built from nothing
---@param opts table|nil { check = false: no check; onCheck = fn(r) }
---@return fun(deadlineMs: integer): boolean step
---@return table state { phase, check (the check's counts and its line), groups }
function MarketStore.FillSteps(h, opts)
    opts = opts or {}
    local dict = Store.Dict()
    local nPlaces = #dict
    local work = { groupOf = {}, textPlace = {}, rivalPlace = {} }
    local state = { phase = "places", groups = h.n }
    local at = 1
    local old = S
    local T = nil
    local tSlot, tWord, tKey, tFirst = nil, nil, nil, nil
    local r = { compared = 0, differ = 0, byField = {}, apart = {}, moved = 0, movedBy = {}, marked = 0, ended = 0, new = 0, poolBefore = GSL.PoolMb() }
    local list, inBatch = {}, {}
    local placeOf = function(f, item)
        if f == "text" then
            return work.textPlace[item]
        end
        return work.rivalPlace[item]
    end
    -- The fill's end, in steps (the release gate's RC5): (a) the place -> group map packed, (b) the gear names copied,
    -- (c) the group -> block lists made, then the store put in place, in one frame, (d) the marks kept since the
    -- building began re-applied in its numbering, the texts marked found, the marks saved.
    local packStep, gbStep, gbStrs, names, nameKey, kept = nil, nil, nil, nil, nil, nil
    local keptStep, resolveStep, saveStep, levelsStep = nil, nil, nil, nil
    local function Finish(deadlineMs)
        if state.phase == "finish: places" then
            packStep = packStep or PackSteps(work.groupOf, nPlaces, GP_W)
            local strs = packStep(deadlineMs)
            if not strs then
                return false
            end
            T.places = strs
            -- (what only the records and the place map needed, let go before the next step, so no step holds it with
            -- the names' copy: the fill's most live stays the store and the index's)
            packStep, work.groupOf = nil, nil
            state.phase, names = "finish: names", {}
            return false
        elseif state.phase == "finish: names" then
            local byName, n = h.byName or EMPTY, 0
            while true do
                local key, item = next(byName, nameKey)
                if key == nil then
                    break
                end
                names[key] = item
                nameKey = key
                n = n + 1
                if n >= PLACE_RUN then
                    n = 0
                    if GetGameTimeMilliseconds() >= deadlineMs then
                        return false
                    end
                end
            end
            T.names = names
            names, nameKey = nil, nil
            state.phase = "finish: put in place"
            return false
        elseif state.phase == "finish: put in place" then
            gbStep = gbStep or GbSteps(T.blocks)
            gbStrs = gbStrs or gbStep(deadlineMs)
            if not gbStrs then
                return false
            end
            kept = heldPlaces
            T.all = heldAll or nil
            heldAll = false
            -- the store in place, in one frame: its derived lists are the ones its records were written with
            S = T
            Store.SetMarketStore(T)
            slotOf, wordId, keyId = tSlot, tWord, tKey
            first, gb = tFirst, gbStrs
            gbStep, gbStrs = nil, nil
            WriteWith(S, slotOf, wordId, keyId)
            writing = nil
            -- the marks of before the building cleared here, at the fill's end, in the frame the new records stand (a reload
            -- before it finds the old records with their marks: verify-4, FOR THE BUILDER 2b); those since, at (d)
            marks, marksCount = {}, 0
            BitsSize(marks, T.n + 1)
            heldPlaces = nil
            MarketStore.Forget()
            state.phase = "finish: marks"
            finishing = state
            return false
        end
        -- (d) the places marked since the building began, marked again in the new numbering, 100 a look (a place with no
        -- group now: its text, so a new kind of a gear name the store holds marks that name's group); then the texts
        -- marked, by a walk of the item list in steps; then the marks saved
        if state.phase == "finish: marks" then
            local dict = Store.Dict()
            keptStep = keptStep or BitsWalkSteps(kept or {}, function(p)
                if GpAt(p) then
                    MarkPlace(p)
                elseif type(dict[p]) == "string" and dict[p] ~= "" then
                    textMarks[dict[p]] = true
                end
            end)
            if not keptStep(deadlineMs) then
                return false
            end
            kept, keptStep = nil, nil
            state.phase = "finish: texts"
            return false
        elseif state.phase == "finish: texts" then
            resolveStep = resolveStep or ResolveSteps()
            if not resolveStep(deadlineMs) then
                return false
            end
            resolveStep = nil
            MarketStore.Forget()
            state.phase = "finish: marks saved"
            return false
        end
        saveStep = saveStep or SaveMarksSteps()
        if not saveStep(deadlineMs) then
            return false
        end
        saveStep = nil
        work = nil
        state.phase = "done"
        if finishing == state then
            finishing = nil
        end
        return true
    end
    local step
    step = function(deadlineMs)
        if opts.stillHeld and state.phase ~= "finish: marks" and state.phase ~= "finish: texts" and state.phase ~= "finish: marks saved" and not opts.stillHeld(h) then
            -- the index was let go (for room, or the scans changed): the fill stops and lets go of it, so the
            -- collections that follow give its memory back (verify-4, FOR THE BUILDER 2a)
            state.Abandon()
            h, work, list, inBatch = nil, nil, nil, nil
            state.phase = "let go"
            return true
        end
        if state.phase == "places" then
            while at <= nPlaces do
                local to = math.min(nPlaces, at + PLACE_RUN - 1)
                PlacesOfIndex(h, at, to, work)
                at = to + 1
                if GetGameTimeMilliseconds() >= deadlineMs then
                    return false
                end
            end
            levelsStep = levelsStep or LevelsSteps(h)
            local levels = levelsStep(deadlineMs)
            if not levels then
                return false
            end
            levelsStep = nil
            writing = { src = h, levels = levels, placeOf = placeOf }
            if opts.check ~= false and not (old and old.n and old.n > 0) then
                r.empty = true
                r.line = CheckLine(r, h)
                state.check = r
                if opts.onCheck then
                    opts.onCheck(r)
                end
            end
            state.phase, at = (opts.check ~= false and old and old.n and old.n > 0) and "check" or "records", 1
            return false
        elseif state.phase == "check" then
            -- the store as it stood, against the index: its groups by the places of the index's texts
            writing = writing or { src = h, levels = LevelsOf(h), placeOf = placeOf }
            if old.all then
                r.allMarked, at = true, h.n + 1
            end
            while at <= h.n do
                local to = math.min(h.n, at + CHECK_RUN - 1)
                for item = at, to do
                    local p = work.textPlace[item]
                    local g = p and GpAt(p)
                    if g then
                        CheckItem(r, h, item, g, work)
                    elseif h.count[item] and h.count[item] > 0 then
                        r.new = r.new + 1
                    end
                end
                at = to + 1
                if GetGameTimeMilliseconds() >= deadlineMs then
                    return false
                end
            end
            r.line = CheckLine(r, h)
            state.check = r
            if opts.onCheck then
                opts.onCheck(r)
            end
            state.phase, at = "records", 1
            return false
        elseif state.phase == "records" then
            -- The new store's records streamed into its own blocks, in order, a block cut as it fills: written with its
            -- own trader slots, words and deal keys; the store in hand (S) stays the saved one until the fill's end, so
            -- marks made meanwhile are saved with it (review-1, R2). The levels are read once (review-1, R1).
            if not T then
                T = NewSaved()
                T.stamp = old and old.stamp or 0
                T.madeStamp = T.stamp
                T.sig = U.Signature(GSL.Deals.Rule(), T.stamp)
                T.n, T.at, T.filledAt = h.n, h.at, GetTimeStamp()
                tSlot, tWord, tKey, tFirst = {}, {}, {}, {}
                writing = writing or { src = h, levels = LevelsOf(h), placeOf = placeOf }
                K = 0
                U.SetLen(0)
            end
            WriteWith(T, tSlot, tWord, tKey)
            newBlocks, newFirst = T.blocks, tFirst
            local w = writing
            local n = 0
            while at <= h.n do
                local start = U.Len() + 1
                if h.count[at] and h.count[at] > 0 then
                    writing = w
                    PutRecord(h, at)
                else
                    PutByte(B90[U.T_NIL])
                end
                EndRecord(at, start)
                at = at + 1
                n = n + 1
                if n >= FILL_RUN then
                    n = 0
                    if GetGameTimeMilliseconds() >= deadlineMs then
                        newBlocks, newFirst = nil, nil
                        WriteWith(S, slotOf, wordId, keyId)
                        return false
                    end
                end
            end
            Flush()
            newBlocks, newFirst = nil, nil
            WriteWith(S, slotOf, wordId, keyId)
            work.textPlace, work.rivalPlace, writing = nil, nil, nil
            state.phase = "finish: places"
            return false
        elseif state.phase:sub(1, 7) == "finish:" then
            return Finish(deadlineMs)
        end
        return true
    end
    -- a fill let go before its end leaves the store as it stood
    state.Abandon = function()
        if state.phase == "finish: marks" or state.phase == "finish: texts" or state.phase == "finish: marks saved" then
            -- (the store was put in place: what is left is the marks kept since the building began, worked at once)
            while not Finish(GetGameTimeMilliseconds() + 1e9) do
            end
            return
        end
        if state.phase ~= "done" and state.phase ~= "abandoned" and state.phase ~= "let go" then
            -- the store in hand was never replaced; where an event replaced the saved one meanwhile (every scan
            -- forgotten), that one is taken (review-1, S4)
            newBlocks, newFirst, writing, T = nil, nil, nil, nil
            K = 0
            U.SetLen(0)
            if Store.MarketStore() ~= S then
                S = Store.MarketStore()
                if S then
                    Derive(true)
                end
            elseif S then
                WriteWith(S, slotOf, wordId, keyId)
            end
            state.phase = "abandoned"
        end
    end
    return step, state
end

---The whole fill at once (tests; the add-on fills through its job, MarketStore.FillJob).
---@param h table
---@return table state
function MarketStore.Fill(h, opts)
    local step, state = MarketStore.FillSteps(h, opts)
    while not step(GetGameTimeMilliseconds() + 1e9) do
    end
    return state
end

---The field check alone (tests): the store as it stands against index h, nothing written.
---@param h table
---@return table r { compared, differ, byField, apart, marked, ended, new, first, line }
function MarketStore.Check(h)
    local step, state = MarketStore.FillSteps(h, { check = true })
    while state.phase ~= "records" and state.phase ~= "done" do
        step(GetGameTimeMilliseconds() + 1e9)
    end
    state.Abandon()
    return state.check or { compared = 0, differ = 0, byField = {}, apart = {}, moved = 0, movedBy = {}, line = "store check: nothing to compare" }
end

-- ---------------------------------------------------------------- the round: marked groups re-worked by today's builder
-- (store4_probe.lua:558-716.) The group pass meets every listing a building would read, in its order, and gives a place
-- not yet in a group one by today's rule of what an item is; places no longer listed leave their group, which is marked.
-- Marked groups none of whose places is listed are written empty here, without the builder (today's builder throws when
-- handed such a group: the design's (n4)). The rest are re-worked in batches by today's builder in its putting-right mode
-- over a scratch of the batch's groups, each batch's records written into their blocks (the blocks no group of the
-- batch falls in are kept as they are), so a reader between batches reads whole records.
local SENTINEL = 2 ^ 40
local ZERO = { __index = function() return 0 end }    -- (the builder's closing sum walks items 1..n: the batch's others count none)
local SENTINEL_MT = { __index = function() return SENTINEL end }
MarketStore.BATCH = 1000            -- groups a batch (the design's 4.3: 9.54 MiB most as the luajit collector runs, at ab66ce8)
local GROUP_BLOCKS = 10             -- scan blocks the group pass walks between two looks at the frame's deadline (40 to 20: RC5; 20 to 10: a step of 20 blocks read whole was 13.7 console ms on the bench, the add-on's step budget 12)

-- ---------------------------------------------------------------- a round reads what its groups touch (console-0540.md F1)
-- Through 0.54.0 a round walked every place of the item list and every listing of every scan before its first batch, and
-- each batch's builder read every scan again (the probe's Coalesce, store4_probe.lua:672-716): a round for ONE marked
-- group took 1.4 s of the add-on's own work on his console (console.log L26301-26305; the bench: 2,567 of its console ms,
-- 1,904 of them the builder reading 193k listings for one item). In release (b) rounds run all session, so a sale
-- coming in would cost that. Now a round's work follows its groups:
--   * the places of its marked groups are found in the place map's strings by their digits (string.find, in C), not by
--     a walk of every place; a round of many groups walks the map once instead (MEMBERS_FIND_MOST);
--   * the group pass and each batch's builder read only the blocks of the scans that hold one of those places (a test of
--     the block by the places' digits, the same way: BlockTest), every other listing being of another group, which the
--     scratch's sentinel passes over anyway; past FILTER_MOST places a block test costs more than the walk, so the walk
--     is read whole as before;
--   * the place map is packed again only in the strings a change falls in.
-- What it gives up, said: a place of a group no event marked, whose listings all ran out by the clock, keeps its group
-- until the 6-hour pass (the design's 4.4 and 4.5: the clock's figures lag until that pass), where through 0.54.0 any round
-- caught it by walking everything. The whole pass (opts.whole) still walks everything.
local MEMBERS_FIND_MOST = 300       -- marked groups up to which their places are found by their digits; past it, one walk
local FILTER_MOST = 48              -- places up to which a scan's block is tested by their digits; past it, read whole
local find, char = string.find, string.char

local function Code3(g)
    return char(B90[floor(g / 8100) % 90], B90[floor(g / 90) % 90], B90[g % 90])
end

---The texts of a group (a button's press: one item's sales, gear of every kind): its places found by their digits in the
---place map's strings, as a round's members are.
---@param g integer
---@return string[]
function MarketStore.TextsOfGroup(g)
    local out, dict = {}, Store.Dict()
    if not S or not g then
        return out
    end
    local code = Code3(g)
    for s0, str in ipairs(S.places) do
        local from = 1
        while true do
            local q = find(str, code, from, true)
            if not q then
                break
            end
            if (q - 1) % GP_W == 0 then
                local t = dict[(s0 - 1) * GP_PER + (q - 1) / GP_W + 1]
                if type(t) == "string" and t ~= "" then
                    out[#out + 1] = t
                end
                from = q + GP_W
            else
                from = q + 1
            end
        end
    end
    return out
end


---A test of a scan's block (15-byte listings, its place the first 3 digits): true where it holds a listing of one of
---`places`; nil where they are too many for the test to cost less than reading the block (FILTER_MOST).
---@param places integer[]
---@param n integer
---@return fun(block: string): boolean|nil
local function BlockTest(places, n)
    if n > FILTER_MOST then
        return nil
    end
    return StoreUtils.PlacesTest(places, n, 15)
end

---The group pass as steps over the scans' blocks (store4_probe.lua:560-595): a listing at a place of `round.rel` (every
---place where nil: the whole pass) is noted listed, and a place with no group is given one by today's rule.
local function GroupPassSteps(round)
    local Finder, Scan, QueryUtils = GSL.Finder, GSL.Scan, GSL.QueryUtils
    local ids = Finder.TraderIds()
    local cursor = QueryUtils.NewCursor(ids, round.at)
    cursor.only = round.only
    local me = GetDisplayName()
    local pieceNames = Finder.PieceNames()
    -- (the gear names this pass makes are kept in the round until the frame that saves the group count with them: a reload
    -- mid-pass finds no name pointing past the count: review-2, S3)
    local over, listed, names, newNames, rel = round.over, round.listed, S.names, round.names, round.rel
    local current, skip, packed = nil, 0, false
    local now = round.at
    local items = nil
    local each = function(position, stack, price, time, seller)
        if time < now or stack <= 0 or price <= 0 or (skip > 0 and seller == skip) then
            return
        end
        local place = position
        if not packed then
            -- A scan in an older form (its own item list, saved before 0.34.0) is read as the builder reads it, by its
            -- item's text: grouped by that text's place in the one item list. Release (b): the Market reads nothing but
            -- the store, so a text the list does not hold is given its place there, as a scan gives a text it meets (one
            -- rule for every item; through step 6 it was passed over, and the index showed it). Only in the whole pass
            -- (a round of given places reads none but those). James's console counts no older-form scan (console.log
            -- L25357: "older forms: 0 scan(s)"). Counted on the round's line.
            local text = items[position]
            place = type(text) == "string" and Store.PlaceOf(text, StoreUtils.ItemNumbers(text)) or nil
            if not place and type(text) == "string" and not rel then
                place = Store.Place(text, StoreUtils.ItemNumbers(text))
                round.olderPassed = round.olderPassed + 1
            end
            if not place then
                return
            end
        end
        if rel and not rel[place] then
            return
        end
        listed[place] = true
        local had = over[place]
        if had == nil then
            had = GpAt(place)
        end
        if had then
            return
        end
        local text = Store.Dict()[place]
        local gearKey, name = Finder.GearKeyOf(text)
        local named = gearKey and (names[gearKey] or newNames[gearKey]) or nil
        local g
        if named and Finder.GearVerdict(name, text, pieceNames) then
            g = named
        else
            round.n = round.n + 1
            g = round.n
            round.added[#round.added + 1] = g
            round.placesOf[g] = {}
            if gearKey and not named then
                newNames[gearKey] = g
            end
        end
        over[place] = g
        round.dirty[floor((place - 1) / GP_PER) + 1] = true
        local members = round.placesOf[g]
        if members then
            members[#members + 1] = place
        end
    end
    return function(deadlineMs)
        while true do
            for _ = 1, GROUP_BLOCKS do
                local traderId, block = QueryUtils.NextBlock(cursor, Scan.Record)
                if not traderId then
                    return true
                end
                if traderId ~= current then
                    local record = Scan.Record(traderId)
                    current, skip, packed = traderId, Scan.SellerPlace(record, me), GSL.ScanUtils.IsPacked(record)
                    items = not packed and Scan.ItemsOf(record) or nil
                end
                StoreUtils.EachSale(block, each, cursor.t0)
            end
            if GetGameTimeMilliseconds() >= deadlineMs then
                return false
            end
        end
    end
end

local function NewScratch(n, at, rule)
    local Finder = GSL.Finder
    return { n = n, byText = {}, text = {}, est = {}, sales = {}, count = setmetatable({}, ZERO), units = {}, total = {}, lo = {}, soonest = {}, traders = {}, deal = {}, gone = {},
        seen = {}, pace = {}, loAt = {}, byName = {}, kinds = {}, tscLow = {}, token = {}, at = at, signature = Finder.IndexSignature(rule), salesAdded = GSL.Query.SalesAdded(),
        scans = #Finder.TraderIds() }
end

---A round as steps: call until it returns true. `opts`: { at (the clock), sameScans (true: no scan came or went since the
---last round), batch (groups a batch), whole (every place read and every group's places found: the 6-hour pass),
---collect (two collections between batches, one a step: the job's), gate = fn(): MB or nil (the pool's refusal, asked
---before each batch, collecting nothing itself), between = fn() (after each batch's collections), stop = fn():
---string|nil (a reason to end at the batch boundary) }.
---Every walk, the store's own writes and the packing of its place map are steps of their own, a look at the deadline
---every PLACE_RUN places or WRITE_RUN records (the release gate's RC5: a step is a frame on his console).
---@return fun(deadlineMs: integer): boolean step
---@return table round { phase, n, before, marked, added, unlisted, empty, batches, groups, stopped, refusedMb }
function MarketStore.RoundSteps(opts)
    opts = opts or {}
    batchMarks = nil        -- (a round before that threw mid-batch left it set: review-2, N2)
    local S0 = S
    local dict = Store.Dict()
    local nPlaces = #dict
    local whole = opts.whole == true
    -- the texts marked, found as the round begins (those marked meanwhile wait for the next round); a round of given
    -- groups (opts.groups: a reading's judging at view) works those alone and leaves every other mark for the next round
    local resolving = {}
    if not opts.groups then
        resolving = textMarks
        textMarks = {}
    end
    local round = { phase = "places", at = opts.at or GetTimeStamp(), n = S.n, before = S.n, added = {}, names = {}, unlisted = 0, empty = 0, batches = 0, groups = 0, marked = marksCount, olderPassed = 0,
        over = {}, listed = {}, placesOf = {}, dirty = {}, rel = nil, only = nil, newPlaces = {} }
    roundGroupOf = round.over
    local rule = GSL.Deals.Rule()
    local w = { at = 1, gateCollected = 0, walkAt = 1 }     -- (the round's work in hand: one upvalue, Lua 5.1's 60 a function)
    -- how far the round is, 0 to 1, for a reading that waits on it (the Market's bar): its walks a tenth, its group pass
    -- two tenths more, its batches the rest
    round.fraction = function()
        local ph = round.phase
        if ph == "places" or ph == "members" then
            return 0.05
        elseif ph == "group pass" or ph == "unlisted" or ph == "lists" or ph == "empties" or ph == "save places" then
            return 0.25
        elseif ph == "batch" then
            return 0.3 + 0.65 * math.min(1, (w.at - 1) / math.max(1, w.list and #w.list or 1))
        end
        return 1
    end
    local BS = opts.batch or MarketStore.BATCH
    local function GroupOf(p)
        local v = round.over[p]
        if v == nil then
            return GpAt(p)
        end
        return v or nil
    end
    local function EndRound(phase)
        -- the round's end: the texts marked meanwhile found by a walk in steps ("texts"), then the marks saved and the
        -- phase it ended in set ("done", "stopped", "refused")
        round.ending = phase
        -- (the groups it re-worked, or may have, wait for their places in the kept orders: MarketOrdersActions)
        if GSL.MarketOrders and round.set then
            GSL.MarketOrders.Moved(round.set, round.added)
        end
        round.phase = "texts"
        round.sub = nil
        batchMarks = nil
        if roundGroupOf == round.over then
            roundGroupOf = nil
        end
        round.over, round.listed, round.placesOf, round.rel, round.only = nil, nil, nil, nil, nil
        return false
    end
    local function Late(deadlineMs)
        return GetGameTimeMilliseconds() >= deadlineMs
    end
    -- the pool's gate (the design's 4.3), its collections one a step: refused only after two (Finder.NoRoom collected two
    -- in one frame, the 128-134 ms frames of console-0540.md F1)
    local function Gated()
        local refused = opts.gate and opts.gate()
        if not refused then
            w.gateCollected = 0
            return "pass"
        end
        if w.gateCollected < 2 then
            w.gateCollected = w.gateCollected + 1
            GSL.Query.Collect(1)
            return "again"
        end
        w.gateCollected = 0
        round.refusedMb = refused
        return "refused"
    end
    -- a text marked: its group marked, or, where its place has none, the place kept as new (the group pass gives it
    -- one where it is listed); a kind the store has not met of gear of a name it holds marks that name's group
    local function Resolved(t, p)
        local g = p and GroupOf(p)
        if p and heldPlaces then
            BitsAdd(heldPlaces, p)
        end
        if g then
            MarkGroup(g)
            return
        end
        if p then
            round.newPlaces[#round.newPlaces + 1] = p
        end
        local key = GSL.Finder.GearKeyOf(t)
        local named = key and S.names[key]
        if named then
            MarkGroup(named)
        end
    end
    local step = function(deadlineMs)
        if round.phase == "texts" then
            w.endStep = w.endStep or ResolveSteps()
            if not w.endStep(deadlineMs) then
                return false
            end
            w.endStep = nil
            round.phase = "marks saved"
            return false
        elseif round.phase == "marks saved" then
            w.endStep = w.endStep or SaveMarksSteps()
            if not w.endStep(deadlineMs) then
                return false
            end
            w.endStep = nil
            round.phase = round.ending
            return true
        end
        if S ~= S0 then
            -- (every scan forgotten meanwhile: the store in hand is another; nothing more is written to it)
            round.stopped = "the store was emptied"
            return EndRound("stopped")
        end
        if round.phase == "places" then
            if not round.gated then
                local g = Gated()
                if g == "again" then
                    return false
                elseif g == "refused" then
                    textMarks = resolving
                    return EndRound("refused")
                end
                round.gated = true
            end
            -- the texts marked, each to its place: by the item list's lookup where it is held (constant time a text),
            -- else by one walk of the item list in steps
            if next(resolving) ~= nil then
                if Store.LookupHeld() then
                    -- (a look at the deadline every 64 texts: 2,400 texts were 42 console ms in one step on the bench,
                    -- review-1 R5; `resolving` is not written by Resolved, so next() resumes from the key kept)
                    local k = 0
                    while true do
                        local t = next(resolving, w.resolveKey)
                        if t == nil then
                            break
                        end
                        w.resolveKey = t
                        Resolved(t, Store.PlaceOf(t, StoreUtils.ItemNumbers(t)))
                        k = k + 1
                        if k % 64 == 0 and Late(deadlineMs) then
                            return false
                        end
                    end
                else
                    while w.walkAt <= nPlaces do
                        local to = math.min(nPlaces, w.walkAt + PLACE_RUN - 1)
                        for q = w.walkAt, to do
                            local t = dict[q]
                            if t and resolving[t] then
                                resolving[t] = false
                                Resolved(t, q)
                            end
                        end
                        w.walkAt = to + 1
                        if Late(deadlineMs) then
                            return false
                        end
                    end
                    for t, unseen in pairs(resolving) do
                        if unseen then
                            Resolved(t, nil)
                        end
                    end
                end
            end
            resolving = nil
            round.marked = marksCount
            round.phase, w.at = "members", 1
            return false
        elseif round.phase == "members" then
            -- the places of every marked group: found by their digits in the place map's strings, or, for many groups
            -- (or the whole pass), by one walk of the map
            if not w.marked then
                if opts.groups then
                    w.marked = {}
                    for g in pairs(opts.groups) do
                        if BitsHas(marks, g) then
                            w.marked[#w.marked + 1] = g
                        end
                    end
                    table.sort(w.marked)
                    round.marked = #w.marked
                else
                    w.marked = BitsList(marks, {})
                end
                w.members = (whole or #w.marked > MEMBERS_FIND_MOST) and "walk" or "find"
                w.init = 1
            end
            while w.init <= #w.marked do
                -- (each marked group's list made, 500 a look at the deadline)
                for i = w.init, math.min(#w.marked, w.init + 499) do
                    round.placesOf[w.marked[i]] = {}
                end
                w.init = w.init + 500
                if Late(deadlineMs) then
                    return false
                end
            end
            if not w.rel then
                -- (the places the group pass reads for, gathered as they are found: the marked groups' and the new)
                w.rel, w.all, w.relN = {}, {}, 0
                for _, q in ipairs(round.newPlaces) do
                    if not w.rel[q] then
                        w.rel[q], w.relN = true, w.relN + 1
                        w.all[w.relN] = q
                    end
                end
            end
            local rel, all = w.rel, w.all
            local placesOf, strs = round.placesOf, S.places
            if w.members == "find" then
                while w.at <= #w.marked do
                    local g = w.marked[w.at]
                    local code, list0 = Code3(g), placesOf[g]
                    for s = 1, #strs do
                        local str, from = strs[s], 1
                        while true do
                            local q = find(str, code, from, true)
                            if not q then
                                break
                            end
                            if (q - 1) % GP_W == 0 then
                                local place = (s - 1) * GP_PER + (q - 1) / GP_W + 1
                                list0[#list0 + 1] = place
                                if not rel[place] then
                                    rel[place], w.relN = true, w.relN + 1
                                    all[w.relN] = place
                                end
                                from = q + GP_W
                            else
                                from = q + 1
                            end
                        end
                    end
                    w.at = w.at + 1
                    if w.at % 2 == 0 and Late(deadlineMs) then      -- (a group's places found in every string of the map: 16 a look ran 32 console ms a step, hitch_bench, est.)
                        return false
                    end
                end
            else
                local mapN = #strs > 0 and ((#strs - 1) * GP_PER + #strs[#strs] / GP_W) or 0
                while w.at <= mapN do
                    local to = math.min(mapN, w.at + PLACE_RUN - 1)
                    for q = w.at, to do
                        local g = GpAt(q)
                        local list0 = g and placesOf[g]
                        if list0 then
                            list0[#list0 + 1] = q
                            if not whole and not rel[q] then
                                rel[q], w.relN = true, w.relN + 1
                                all[w.relN] = q
                            end
                        elseif g and whole then
                            placesOf[g] = { q }
                        end
                    end
                    w.at = to + 1
                    if Late(deadlineMs) then
                        return false
                    end
                end
            end
            -- the places the group pass reads for: the marked groups' and the new; the scans' blocks tested by them
            if not whole then
                round.rel, round.only = rel, BlockTest(all, w.relN)
            end
            w.marked, w.members, w.rel, w.all = nil, nil, nil, nil
            w.groupStep = GroupPassSteps(round)
            round.phase, w.at = "group pass", 1
            return false
        elseif round.phase == "group pass" then
            if not w.groupStep(deadlineMs) then
                return false
            end
            w.groupStep = nil
            for _, g in ipairs(round.added) do
                MarkGroup(g)
            end
            round.phase, w.at = "unlisted", 1
            return false
        elseif round.phase == "unlisted" then
            -- places no longer listed leave their group, which is marked: the places read for (every place with a group in
            -- the whole pass)
            local listed, over = round.listed, round.over
            if whole then
                while w.at <= nPlaces do
                    local to = math.min(nPlaces, w.at + PLACE_RUN - 1)
                    for q = w.at, to do
                        local g = GroupOf(q)
                        if g and not listed[q] then
                            over[q] = false
                            round.dirty[floor((q - 1) / GP_PER) + 1] = true
                            if not BitsHas(marks, g) then
                                round.unlisted = round.unlisted + 1
                            end
                            MarkGroup(g)
                        end
                    end
                    w.at = to + 1
                    if Late(deadlineMs) then
                        return false
                    end
                end
            else
                for q in pairs(round.rel) do
                    if not listed[q] and GroupOf(q) then
                        over[q] = false
                        round.dirty[floor((q - 1) / GP_PER) + 1] = true
                        round.unlisted = round.unlisted + 1
                    end
                end
            end
            round.phase = "lists"
            return false
        elseif round.phase == "lists" then
            -- the marked groups whose places were found, ascending (the bits' order), parted into those with a listed
            -- place and those with none, which are written empty, now, without the builder (a group marked since the
            -- places were found waits for the next round); a look at the deadline every 32 numbers of the bits
            if not w.list then
                w.list, w.empties, round.set, round.walk = {}, {}, {}, 1
                batchMarks = {}         -- (marks made from here until the empty groups are written outlive it: review-3, F3)
            end
            local set, placesOf, listed = round.set, round.placesOf, round.listed
            while round.walk <= #marks do
                local k = round.walk
                local x = marks[k]
                if x > 0 then
                    local base = (k - 1) * BITS
                    for bit = 0, BITS - 1 do
                        if x % 2 == 1 then
                            local g = base + bit + 1
                            local mine = placesOf[g]
                            if mine or whole then
                                local any = false
                                for _, q in ipairs(mine or EMPTY) do
                                    if listed[q] and GroupOf(q) == g then
                                        any = true
                                        break
                                    end
                                end
                                if any then
                                    w.list[#w.list + 1] = g
                                else
                                    w.empties[#w.empties + 1] = g
                                end
                                set[g] = true
                            end
                            x = x - 1
                        end
                        x = x / 2
                        if x == 0 then
                            break
                        end
                    end
                end
                round.walk = k + 1
                if k % 32 == 0 and Late(deadlineMs) then
                    return false
                end
            end
            round.empty, round.groups = #w.empties, #w.empties
            if #w.empties > 0 then
                local only = {}
                for _, g in ipairs(w.empties) do
                    only[g] = true
                end
                w.emptyStep = WriteGroupsSteps(w.empties, { count = setmetatable({}, ZERO) }, only, function() return nil end)
                round.phase = "empties"
            else
                batchMarks = nil
                round.phase = "save places"
            end
            return false
        elseif round.phase == "empties" then
            local done = w.emptyStep(deadlineMs)
            if not done then
                return false
            elseif done == "gone" then
                round.stopped = "the store was emptied"
                return EndRound("stopped")
            end
            w.emptyStep = nil
            local emptiedSet = {}
            for _, g in ipairs(w.empties) do
                if not batchMarks[g] and BitsDel(marks, g) then
                    marksCount = marksCount - 1
                end
                emptiedSet[g] = true
            end
            batchMarks = nil
            if GSL.MarketOrders then
                GSL.MarketOrders.Moved(emptiedSet, nil)        -- (review-2 R3, as the batch's end)
            end
            w.empties = nil
            round.phase = "save places"
            return false
        elseif round.phase == "save places" then
            -- the group count and the place map's strings a change fell in, saved now: a UI going mid-round finds the new
            -- groups counted (their names point inside it) and marked (review-1, S1 and S2). A place freed meanwhile was
            -- written by PlacesFreed and left the round's changes (review-3, F2).
            local strs, over, dirty = S.places, round.over, round.dirty
            local mapN = #strs > 0 and ((#strs - 1) * GP_PER + #strs[#strs] / GP_W) or 0
            local most = mapN
            for q in pairs(over) do
                if q > most then
                    most = q
                end
            end
            local R, newStrs = {}, {}
            for s = 1, math.ceil(most / GP_PER) do
                if dirty[s] or s > #strs or (s == #strs and most > mapN) then
                    local a = (s - 1) * GP_PER + 1
                    local b = math.min(s * GP_PER, most)
                    for q = a, b do
                        local v = over[q]
                        if v == nil then
                            v = GpAt(q) or 0
                        end
                        R[q - a + 1] = v or 0
                    end
                    newStrs[s] = U.PackRange(R, 1, b - a + 1, GP_W)
                else
                    newStrs[s] = strs[s]
                end
            end
            S.n = round.n
            S.places = newStrs
            for key, g in pairs(round.names) do
                S.names[key] = g
            end
            round.dirty = {}
            round.phase, w.at = "batch", 1
            return false
        elseif round.phase == "batch" then
            if round.sub == nil then
                if w.at > #w.list then
                    return EndRound("done")
                end
                local why = opts.stop and opts.stop()
                if why then
                    round.stopped = why
                    return EndRound("stopped")
                end
                local g = Gated()
                if g == "again" then
                    return false
                elseif g == "refused" then
                    return EndRound("refused")
                end
                -- the batch's scratch: its groups' texts (the rest read as another group's: the sentinel, which the
                -- putting right passes over), its gear names, and the places it is for: read off the places found
                w.groups = {}
                for i = w.at, math.min(#w.list, w.at + BS - 1) do
                    w.groups[#w.groups + 1] = w.list[i]
                end
                w.at = w.at + #w.groups
                w.scratch = NewScratch(S.n, round.at, rule)
                w.inBatch, w.touched = {}, {}
                w.places, w.k = {}, 1
                batchMarks = {}         -- (marks made from the batch's begin outlive its end: review-1, S3)
                round.sub = "scratch"
                return false
            elseif round.sub == "scratch" then
                -- the batch's texts, gear names and places, read off the places found, a look at the deadline every 16
                -- groups (a batch of 1,000 in one step was 35 console ms on the bench)
                local raw, places, n = w.scratch.byText, w.places, #w.places
                while w.k <= #w.groups do
                    local g0 = w.groups[w.k]
                    w.k = w.k + 1
                    w.inBatch[g0] = true
                    w.touched[g0] = true
                    for _, q in ipairs(round.placesOf[g0] or EMPTY) do
                        if GroupOf(q) == g0 then
                            local t = dict[q]
                            raw[t] = g0
                            n = n + 1
                            places[n] = q
                            local key = GSL.Finder.GearKeyOf(t)
                            if key and S.names[key] == g0 then
                                w.scratch.byName[key] = g0
                            end
                        end
                    end
                    if w.k % 16 == 0 and Late(deadlineMs) then
                        return false
                    end
                end
                -- (a round of one batch reads with the group pass's own test, whose places hold the batch's: each block's
                -- answer is kept, so no block is tested twice)
                round.batchPlaces, round.batchOnly = places, (round.only and #w.list <= BS) and round.only or BlockTest(places, n)
                w.places = nil
                setmetatable(raw, SENTINEL_MT)
                round.sub, round.building = "builder", true
                return false
            elseif round.sub == "builder" then
                if not w.batchStep then
                    -- (the first batch of a round: sameScans only where no scan came or went since the last round, the
                    -- design's 4.4)
                    w.batchStep = GSL.Finder.Builder(rule, nil, { held = w.scratch, touched = w.touched, sameScans = opts.sameScans == true or round.batches > 0, only = round.batchOnly, noTotals = true })
                    return false
                end
                if not w.batchStep(deadlineMs) then
                    return false
                end
                w.batchStep = nil
                round.building = false
                setmetatable(w.scratch.byText, nil)
                w.textPlace, w.rivalPlace, w.k = {}, {}, 1
                round.sub = "places"
                return false
            elseif round.sub == "places" then
                -- the places of the batch's texts: read off the places found, a look at the deadline every 100
                local places = round.batchPlaces
                while w.k <= #places do
                    local q = places[w.k]
                    w.k = w.k + 1
                    local g = GroupOf(q)
                    local t = dict[q]
                    if g and w.scratch.text[g] == t then
                        w.textPlace[g] = q
                    end
                    if g and w.scratch.rivalKind and w.scratch.rivalKind[g] == t then
                        w.rivalPlace[g] = q
                    end
                    if w.k % 100 == 0 and Late(deadlineMs) then
                        return false
                    end
                end
                round.batchPlaces, round.batchOnly = nil, nil
                local tp, rp = w.textPlace, w.rivalPlace
                w.writeStep = WriteGroupsSteps(w.groups, w.scratch, w.touched, function(f, g)
                    if f == "text" then
                        return tp[g]
                    end
                    return rp[g]
                end)
                round.sub = "write"
                return false
            elseif round.sub == "write" then
                -- the records of the batch written into their blocks, in place in one frame at the write's end, its marks
                -- cleared in that frame (but those made while it ran: verify-4, C6)
                local done = w.writeStep(deadlineMs)
                if not done then
                    return false
                elseif done == "gone" then
                    round.stopped = "the store was emptied"
                    return EndRound("stopped")
                end
                w.writeStep = nil
                for _, g in ipairs(w.groups) do
                    if not batchMarks[g] and BitsDel(marks, g) then
                        marksCount = marksCount - 1
                    end
                end
                batchMarks = nil
                -- (the kept orders told in the frame the marks are cleared: a UI going before the round's end would
                -- otherwise lose both: review-2 R3)
                if GSL.MarketOrders then
                    local set = {}
                    for _, g in ipairs(w.groups) do
                        set[g] = true
                    end
                    GSL.MarketOrders.Moved(set, nil)
                end
                round.batches, round.groups = round.batches + 1, round.groups + #w.groups
                w.scratch, w.inBatch, w.touched, w.groups, w.textPlace, w.rivalPlace = nil, nil, nil, nil, nil, nil
                -- two collections between batches (the design's 4.3), one a step: never two in one frame (console-0540.md
                -- F1: the round's longest frames, 128-137 ms, were two collections together); none after the last
                round.sub = (opts.collect and w.at <= #w.list) and "collect 1" or nil
                if not round.sub and opts.between then
                    opts.between(round)
                end
                return false
            elseif round.sub == "collect 1" then
                GSL.Query.Collect(1)
                round.sub = "collect 2"
                return false
            elseif round.sub == "collect 2" then
                GSL.Query.Collect(1)
                round.sub = nil
                if opts.between then
                    opts.between(round)
                end
                return false
            end
        end
        return true
    end
    return step, round
end

---A whole round at once (tests; the add-on runs it through its job).
function MarketStore.Round(opts)
    local step, round = MarketStore.RoundSteps(opts)
    while not step(GetGameTimeMilliseconds() + 1e9) do
    end
    return round
end

---Tests: the store built from nothing by the round's own path (every place new, every group marked): the reference the
---fill is held to (the design's (m)). Release (a') never does this on a console.
function MarketStore.BuildForTests(at)
    MarketStore.Begin()
    S.at = at
    return MarketStore.Round({ at = at, whole = true })
end

-- ---------------------------------------------------------------- the view: the index's shape over the records
-- What today's readers read, as the index holds it, answered from the records: each field a table whose look-up reads that
-- figure of that group (constant time, a few bytes walked, nothing made for a number or a text). Made once and kept.
local view = nil
local DEAL = {}         -- the one deal row decoded, reused: a reader takes its figures and keeps no row
local dealOf = nil
dealCacheForget = function()
    dealOf = nil
end
---Another numbering of the groups (a store read, made empty or renumbered): a reading's rows name groups of the one before,
---so the token moves (Finder.IndexToken), and the categories asked of the game for the Market's category ticks, kept by
---group number on the view as the index kept them on itself (`held.category`), are let go.
function MarketStore.NewNumbering()
    token = {}
    if view then
        view.category = nil
    end
end
function MarketStore.View()
    if view then
        return view
    end
    local v = {}
    for _, f in ipairs(FIELDS) do
        if KIND[f] ~= "levels" and f ~= "deal" then
            v[f] = setmetatable({}, { __index = function(_, g)
                if type(g) ~= "number" then
                    return nil
                end
                return MarketStore.Field(g, f)
            end })
        end
    end
    -- (a group with no record counts no listing, as an index's item does once its last listing went)
    v.count = setmetatable({}, { __index = function(_, g)
        if type(g) ~= "number" then
            return nil
        end
        return MarketStore.Field(g, "count") or 0
    end })
    v.deal = setmetatable({}, { __index = function(_, g)
        if type(g) ~= "number" or not S then
            return nil
        end
        local block, i = Locate(g, FIELDNO.deal)
        if not block then
            return nil
        end
        if dealOf ~= g then
            for k in pairs(DEAL) do
                DEAL[k] = nil
            end
            if U.ReadTableInto(block, i, S.keys, DEAL) == nil then
                dealOf = nil
                return nil
            end
            if DEAL.trader then
                DEAL.trader = S.traders[DEAL.trader]
            end
            dealOf = g
        end
        return DEAL
    end })
    local function Level(which)
        local RANK_SPAN = GSL.Finder.RANK_SPAN
        return setmetatable({}, { __index = function(_, slot)
            local g = floor(slot / RANK_SPAN)
            return MarketStore.FieldLevel(g, slot - g * RANK_SPAN, which)
        end })
    end
    v.rankEst, v.rankTsc, v.rankBasis = Level(1), Level(2), Level(3)
    v.byText = setmetatable({}, { __index = function(_, text)
        if not S or type(text) ~= "string" then
            return nil
        end
        if not Store.LookupHeld() then
            MarketStore.WantLookup()     -- (made at the readers' first need, in steps; until then no answer)
            return nil
        end
        local p = Store.PlaceOf(text, StoreUtils.ItemNumbers(text))
        return p and GpAt(p) or nil
    end })
    v.byName = setmetatable({}, { __index = function(_, key)
        return S and S.names[key] or nil
    end })
    v.isStore = true
    view = v
    return v
end

---@return boolean the store holds records a reader may read (filled at least once)
function MarketStore.Readable()
    return aside == nil and S ~= nil and S.n > 0
end

-- The item list's lookup (text -> place), made at the readers' first need as a stepped job when no scan has made it, and
-- only while the store is read (the design's 2.5). Until it is made the reader answers nothing, as today with no index.
local lookupJob = nil
function MarketStore.WantLookup()
    if lookupJob or Store.LookupHeld() then
        return
    end
    local step = Store.LookupSteps()
    local startedMs, poolBefore = GetGameTimeMilliseconds(), GSL.PoolMb()
    lookupJob = GSL.Query.Enqueue({
        label = "the market store's item lookup",
        quiet = true,
        Step = function(_job, deadlineMs)
            if aside then
                return true
            end
            local ok, done = pcall(step, deadlineMs)
            if not ok then
                MarketStore.SetAside("the item lookup", done)
                return true
            end
            return done
        end,
        Done = function(_job, dropped)
            lookupJob = nil
            if not dropped and not aside then
                local pool = GSL.PoolMb()
                GSL.Log("store: the item list's lookup made for tooltips in %d ms (%s -> %s MB)", GetGameTimeMilliseconds() - startedMs,
                    poolBefore and string.format("%.2f", poolBefore) or "?", pool and string.format("%.2f", pool) or "?")
                MarketStore.SeePool(pool, "the market store's item lookup")
            end
        end,
    })
end

---The view's figures that are the store's as a whole (its count, its clock), set as it is handed out.
function MarketStore.ViewOf()
    local v = MarketStore.View()
    v.n, v.at = S and S.n or 0, S and S.at or 0
    return v
end

-- ---------------------------------------------------------------- the session's rise: the add-on pool from this file's run to its highest
-- James, 2026-12-08: "youd just need to make sure we dont go over 60mb growth or so while swapping". The highest is this
-- file's own reading, over the whole session: every job's step and every scan's page (Query.PaceCollector), every store
-- job and each second the store waits (verify-4, FOR THE BUILDER 6).
local poolAtFiles = GSL.PoolMb()
local poolAtLoad = nil
local loadedMs = nil
local rise = { mb = nil, ms = nil, label = nil, scene = nil }

---@param pool number the add-on pool read, MB
---@param label string|nil what was running (a job's label, "a scan")
function MarketStore.SeePool(pool, label)
    if pool and (not rise.mb or pool > rise.mb) then
        rise.mb, rise.ms, rise.label = pool, GetGameTimeMilliseconds(), label
        local scene = SCENE_MANAGER and SCENE_MANAGER.GetCurrentScene and SCENE_MANAGER:GetCurrentScene()
        rise.scene = scene and scene.GetName and scene:GetName() or nil
    end
end

---@return number|nil the add-on pool at this add-on's load event, MB (the first Market reading's line: FinderActions)
function MarketStore.PoolAtLoad()
    return poolAtLoad
end

---What the store holds, for the "held:" line: groups numbered, groups with a record, and the bytes of its saved strings
---(the records' blocks, the place map and the kept orders: the store's whole size, counted string by string).
---@return integer groups, integer records, number bytes
function MarketStore.Held()
    if not S then
        return 0, 0, 0
    end
    local records, bytes = 0, 0
    for _, list in pairs({ S.blocks or {}, S.places or {}, S.orders or {} }) do
        for _, v in pairs(list) do
            if type(v) == "string" then
                bytes = bytes + #v
            elseif type(v) == "table" then
                -- (the kept orders: a list of strings by sort)
                for _, str in pairs(v) do
                    if type(str) == "string" then
                        bytes = bytes + #str
                    end
                end
            end
        end
    end
    for g = 1, S.n do
        if MarketStore.HasRecord(g) then
            records = records + 1
        end
    end
    return S.n, records, bytes
end

---The rise line (the design's 5.3, as amended): written at the end of every store job and as the UI goes.
function MarketStore.RiseLine()
    local now = GSL.PoolMb()
    MarketStore.SeePool(now, nil)
    local from = poolAtFiles or poolAtLoad
    if not (from and rise.mb) then
        return
    end
    GSL.Log("store: since this add-on's files ran the add-on pool rose from %.2f MB (%s at its load event) to its highest %.2f MB (%+.2f MB) at %d s, during %s in %s; now %s MB",
        from, poolAtLoad and string.format("%.2f", poolAtLoad) or "?", rise.mb, rise.mb - from, math.floor(((rise.ms or 0) - (loadedMs or 0)) / 1000),
        rise.label and ("\"" .. rise.label .. "\"") or "no job of the add-on's", tostring(rise.scene or "no scene"), now and string.format("%.2f", now) or "?")
end

-- ---------------------------------------------------------------- events: what each marks (the design's 3, as amended by verify-4)
local ev = { landings = 0, others = 0, scans = 0, dropped = 0, added = 0, went = 0, sales = 0, freed = 0, changed = 0 }
local lastScanMs = nil          -- the last scan event (a scan begun, a page, an end): a round waits a quiet minute after it
local arrivedMs = nil
local roundStop = nil           -- why a running round ends at its batch boundary
-- A scan came or went (a landing, a scan changed, dropped or forgotten) since the last round ended whole: that round's
-- first batch reads every scan's figures anew (sameScans false, the design's 4.4). True at a UI load: what came between
-- two sessions is not known here.
local scanEventSince, scanSeenMidRound = true, false
local EnsureTick                -- below

local function Live()
    -- marks are kept only where there are records to keep right, or a building whose fill will make them
    return aside == nil and S ~= nil and (S.n > 0 or heldPlaces ~= nil)
end

---A place marked, or, where the store has no group for it, its text (a new kind of a gear name the store holds is that
---name's group: ResolveTexts).
local function MarkPlaceOrText(p)
    if GpAt(p) then
        MarkPlace(p)
    elseif heldPlaces then
        BitsAdd(heldPlaces, p)      -- (worked by place and text at the fill's end)
    else
        local t = Store.Dict()[p]
        if type(t) == "string" and t ~= "" then
            textMarks[t] = true
        end
    end
end

local function MarkRecord(record)
    if not record then
        return
    end
    if GSL.ScanUtils.IsPacked(record) then
        -- Every listing's item place read where it lies (15 bytes a listing, its place its first 3 digits: as
        -- ScanUtils.EachItem reads it, without the set of items met that it makes: marking a place twice costs nothing).
        local ReadDigits = GSL.StoreUtils.ReadDigits
        for _, block in ipairs(record.blocks) do
            for at = 1, #block - 14, 15 do
                MarkPlaceOrText(ReadDigits(block, at, 3))
            end
        end
    else
        -- (a scan in an older form names its items by their text)
        GSL.ScanUtils.EachItem(record, function(_item, text)
            MarketStore.MarkText(text)
        end)
    end
end

-- The records a landing names are walked in steps, never in the landing's frame (the second release gate could not
-- settle that frame's time; hitch_bench's landing figures, owner's scale: the walk of the old and the new record took
-- 40-41 console ms of it, the add-on's step budget being 12). The landing keeps a reference to each record; a job on the
-- queue walks them a block at a time (120 listings at most, about 1 console ms) until its deadline. The queue is free
-- only once the job ends, so no fill or round begins with a landing's marks unwalked (both wait for the queue); the UI
-- going walks what is left at once, before the marks are saved.
local walkQ, walkKind, walkHead, walkTail = {}, {}, 1, 0
local walkRec, walkRecKind, walkBlock = nil, nil, 1
local markingJob = nil

---@param kind string "scan" (a scan record) or "gone" (a gone record of the packed form)
local function WalkLater(kind, record)
    if record then
        walkTail = walkTail + 1
        walkQ[walkTail], walkKind[walkTail] = record, kind
    end
end

local function WalkNone()
    for i = walkHead, walkTail do
        walkQ[i], walkKind[i] = nil, nil
    end
    walkHead, walkTail, walkRec, walkRecKind, walkBlock = 1, 0, nil, nil, 1
end

---@return boolean every record waiting walked
local function WalkSteps(deadlineMs)
    if not Live() then
        WalkNone()      -- (no records to keep right: nothing is marked, as at the landing)
        return true
    end
    while true do
        if not walkRec then
            if walkHead > walkTail then
                walkHead, walkTail = 1, 0
                return true
            end
            walkRec, walkRecKind, walkBlock = walkQ[walkHead], walkKind[walkHead], 1
            walkQ[walkHead], walkKind[walkHead] = nil, nil
            walkHead = walkHead + 1
            if walkRecKind == "scan" and not GSL.ScanUtils.IsPacked(walkRec) then
                MarkRecord(walkRec)     -- (a scan in an older form: walked whole, by its texts)
                walkRec = nil
            end
        else
            local block = walkRec.blocks[walkBlock]
            if not block then
                walkRec = nil
            else
                if walkRecKind == "gone" then
                    GSL.GoneUtils.EachPacked(block, MarkPlaceOrText)
                else
                    local ReadDigits = GSL.StoreUtils.ReadDigits
                    for at = 1, #block - 14, 15 do
                        MarkPlaceOrText(ReadDigits(block, at, 3))
                    end
                end
                walkBlock = walkBlock + 1
                if GetGameTimeMilliseconds() >= deadlineMs then
                    return false
                end
            end
        end
    end
end

local function WantWalk()
    if markingJob or (not walkRec and walkHead > walkTail) then
        return
    end
    markingJob = GSL.Query.Enqueue({
        label = "the market store's marking",
        quiet = true,
        Step = function(_job, deadlineMs)
            if aside then
                return true
            end
            local ok, done = pcall(WalkSteps, deadlineMs)
            if not ok then
                MarketStore.SetAside("the marking", done)
                return true
            end
            return done
        end,
        Done = function()
            markingJob = nil
            if not aside then
                MarketStore.Call("the marking's end", EnsureTick)
            end
        end,
    })
end

---What a landing left to walk, walked now (the UI going: the marks are saved next).
function MarketStore.WalkNow()
    WalkSteps(GetGameTimeMilliseconds() + 1e9)
end

-- A trader whose scan is dropped (for room) takes its listings gone out of every item's gone figures too (a building
-- counts the gone listings of the traders whose scans are kept): the items of its gone records are marked as well.
local function GoneRecordOf(traderId)
    local record = GSL.Gone and GSL.Gone.Record and GSL.Gone.Record(traderId)
    if type(record) == "table" and record.v == 2 and type(record.blocks) == "table" then
        return record
    end
    return nil
end

local function MarkDropped(dropped)
    for _, one in ipairs(dropped or EMPTY) do
        WalkLater("scan", one.record)
        WalkLater("gone", GoneRecordOf(one.guildId))
        ev.dropped = ev.dropped + 1
    end
end

local function OnScans(event, data)
    if event == "page" or event == "begun" then
        lastScanMs = GetGameTimeMilliseconds()
        roundStop = "a scan began"
        if event == "page" then
            MarketStore.SeePool(GSL.PoolMb(), "a scan")
        end
        return
    end
    if event == "scanned" then
        lastScanMs = GetGameTimeMilliseconds()
        return
    end
    if not Live() then
        return
    end
    if event == "replaced" or event == "changed" then
        scanEventSince, scanSeenMidRound = true, true
    end
    if event == "replaced" and data then
        lastScanMs = GetGameTimeMilliseconds()
        ev.landings = ev.landings + 1
        WalkLater("scan", data.old)
        if data.base and data.base ~= data.old then
            WalkLater("scan", data.base)
        end
        MarkDropped(data.dropped)
        WalkLater("scan", GSL.Scan.Record(data.guildId))
        WantWalk()
    elseif event == "changed" then
        ev.changed = ev.changed + 1
        data = data or EMPTY
        if data.why == 4 then
            MarketStore.Emptied()
        elseif data.why == 3 then
            for place in pairs(data.places or EMPTY) do
                MarkPlaceOrText(place)
            end
        elseif data.guildId then
            lastScanMs = GetGameTimeMilliseconds()
            WalkLater("scan", GSL.Scan.Record(data.guildId))
            MarkDropped(data.dropped)
            WantWalk()
        else
            MarketStore.MarkAll("the scans changed")
        end
    elseif (event == "bought" or event == "went" or event == "added") and data then
        if event == "added" and data.own then
            return      -- (the player's own listing: no listing of the index's, as a building leaves them out)
        end
        local record = GSL.Scan.Record(data.guildId)
        if record and GSL.ScanUtils.IsPacked(record) and type(data.item) == "number" then
            MarkPlaceOrText(data.item)
        elseif record and type(data.item) == "number" then
            MarketStore.MarkText(GSL.Scan.ItemsOf(record)[data.item])
        end
        if event == "added" then
            ev.added = ev.added + 1
        else
            ev.went = ev.went + 1
        end
    end
    EnsureTick()
end
GSL.Scan.Listen(function(event, data)
    MarketStore.Call("OnScans", OnScans, event, data)
end)

---A sale came into the ledger: its item's record is marked (by its text, found at the next walk of the item list).
---@param ledgerItem integer
function MarketStore.SaleAdded(ledgerItem)
    if not Live() then
        return
    end
    local text = Store.Items()[ledgerItem]
    if text then
        MarketStore.MarkText(text)
        ev.sales = ev.sales + 1
        EnsureTick()
    end
end

---Places of the one item list freed (the daily pass: Store.FreeUnnamed; Store.FreePlace): each is given to the next new
---item, so the store lets go of it: its group is marked and its entry cleared (the design's 2.8, applied to the frees the
---daily pass makes at ab66ce8).
---@param places integer[]
function MarketStore.PlacesFreed(places)
    if not S or S.n == 0 then
        return
    end
    local dict = Store.Dict()
    local n = math.max(#dict, #places > 0 and places[#places] or 0)
    local arr, any = {}, false
    for q = 1, n do
        arr[q] = GpAt(q) or 0
    end
    for _, q in ipairs(places) do
        local g = arr[q]
        if g and g ~= 0 then
            MarkGroup(g)
            arr[q] = 0
            any = true
        end
        if roundGroupOf and roundGroupOf[q] then
            roundGroupOf[q] = false     -- (a round under way packs its map later: the place stays freed: review-3, F2)
        end
        ev.freed = ev.freed + 1
    end
    if any then
        S.places = U.Pack(arr, n, GP_W)
        EnsureTick()
    end
end

-- ---------------------------------------------------------------- the jobs: the fill after a fresh building, the round
-- (Each job's step and end run guarded: a throw sets the store aside and ends the job; once aside, a job ends at its next
-- step and its end says nothing.)
local function GuardedStep(label, fn)
    return function(job, deadlineMs)
        if aside then
            return true
        end
        local ok, done = pcall(fn, job, deadlineMs)
        if not ok then
            MarketStore.SetAside(label, done)
            return true
        end
        return done
    end
end
local function GuardedDone(label, fn)
    return function(job, dropped)
        local ok, err = pcall(fn, job, dropped)
        if not ok then
            MarketStore.SetAside(label, err)
        end
    end
end
MarketStore.GuardedStep, MarketStore.GuardedDone = GuardedStep, GuardedDone
---@return table|nil the saved store in hand (the kept orders live in it: MarketOrdersActions)
function MarketStore.Saved()
    return S
end
local QUIET_MS = 60000          -- a round waits this long after the last scan event (James's call: the design's 4.2)
local ARRIVAL_MS = 20000        -- and this long after the world is entered
local ROUND_ROOM_MB = 13        -- asked before each batch (the design's 4.3: 9.54 MiB most at ab66ce8 as the luajit collector runs, rounded up)
local FILL_ROOM_MB = 6          -- asked before a fill (verify-4, FOR THE BUILDER 2c: 3.96 MiB allocated, 3.77 most live, luajit)
local roundJob, fillJob = nil, nil
local fillState, roundState = nil, nil     -- (the jobs' states, for the hitch bench's steps by phase: PhaseForTests)
local fillWanted = nil          -- the token of the index a fill waits for (no reference to the index itself)
local refusals = { n = 0, since = nil, said = false }
local firstMarkMs = nil

local function MarksWait()
    return marksCount > 0 or next(textMarks) ~= nil or CompanionsDue()
end

---The Market's index was built from nothing (FinderActions, where a building ends): the store is filled from it once the
---queue is free of the work that follows a building.
---@param held table the index just built
function MarketStore.IndexBuilt(held)
    if not S then
        return
    end
    if held.tscLoading then
        GSL.Log("store: not filled from the index just built: TSC Price Fetcher's table was still being read; the records stand as they were")
        MarketStore.BuildEnded()
        return
    end
    fillWanted = held.token
    EnsureTick()
end

local function FillJob(held)
    local step, state = nil, nil
    local refusedMb = nil
    fillJob = GSL.Query.Enqueue({
        label = "the market store's fill",
        Step = GuardedStep("the fill", function(_job, deadlineMs)
            if not step then
                if GSL.Finder.IndexHeld() ~= held then
                    held = nil
                    return true
                end
                refusedMb = GSL.Finder.NoRoom(FILL_ROOM_MB)
                if refusedMb then
                    held = nil
                    return true
                end
                step, state = MarketStore.FillSteps(held, { stillHeld = function(h) return GSL.Finder.IndexHeld() == h end })
                fillState = state
            end
            MarketStore.SeePool(GSL.PoolMb(), "the market store's fill")
            local done = step(deadlineMs)
            if done then
                held, step = nil, nil       -- (no reference to the index is kept past the fill)
            end
            return done
        end),
        Done = GuardedDone("the fill's end", function(_job, dropped)
            fillJob, fillState = nil, nil
            if aside then
                return
            end
            if refusedMb then
                GSL.Log("store: not filled: the add-on pool at %.2f MB is within %d MB of the limit; the records stand as they were, the marks kept", refusedMb, FILL_ROOM_MB)
                MarketStore.BuildEnded()
            elseif not state then
                GSL.Log("store: not filled: the index it was to be filled from was let go first")
                MarketStore.BuildEnded()
            else
                if state.phase == "done" then
                    -- one line a fill: the check of the store as it stood, then what it holds now (the design's 5.1.4)
                    local bytes = 0
                    for _, b in ipairs(S.blocks) do
                        bytes = bytes + #b
                    end
                    GSL.Log("%s; filled: %d group(s) in %d block(s), %.0f KB of text; %d group(s) marked since its building began",
                        state.check and state.check.line or "store check: none", S.n, #S.blocks, bytes / 1024, marksCount)
                else
                    if state.check then
                        GSL.Log("%s", state.check.line)
                    end
                    if state.Abandon then
                        state.Abandon()
                    end
                    MarketStore.BuildEnded()
                    GSL.Log("store: the fill stopped (%s): the records stand as they were", dropped and "dropped" or tostring(state.phase))
                end
            end
            state = nil
            MarketStore.RiseLine()
            EnsureTick()
        end),
    })
end

---@return boolean a fill is on the queue (tests)
function MarketStore.Filling()
    return fillJob ~= nil
end

-- The 6-hour pass (release (b), the design's 4.4): every group marked and re-worked by rounds that read every place and
-- every scan (opts.whole), at the Market's first reading more than 6 h after the store's last whole pass or fill. Its
-- time is the store's `at`, set when a pass ends whole.
local PASS_S = 6 * 3600
---@param now integer
---@return boolean the store's figures are more than 6 h old (the clock's figures: expiries, decay, the sales window)
function MarketStore.PassDue(now)
    -- (or every record marked: the deal rule or the averages' stamp differs, Gone's records changed by other hands:
    -- the design's 4.4 "or with another signature"; review-1 R7)
    return S ~= nil and S.n > 0 and not pass.why and (S.all == true or now - (S.at or 0) >= PASS_S or not MarketStore.Accepted())
end
---Every group marked for a whole pass: whole words of the marks' bits, nothing a group.
---@param why string
function MarketStore.WholePass(why)
    if not S or S.n == 0 then
        return
    end
    BitsSize(marks, S.n)
    local last = floor((S.n - 1) / BITS) + 1
    for k = 1, last - 1 do
        marks[k] = 2 ^ BITS - 1
    end
    marks[last] = 2 ^ (S.n - (last - 1) * BITS) - 1
    marksCount = S.n
    if not pass.why then
        pass.events, pass.beganMs, pass.rounds = nil, GetGameTimeMilliseconds(), 0
    end
    pass.why = why
    GSL.Log("store: the whole pass begins (%s): every one of %d group(s) marked, re-worked in rounds of batches of %d, gated", why, S.n, MarketStore.BATCH)
    EnsureTick()
end
---@return string|nil why a whole pass runs
function MarketStore.PassWhy()
    return pass.why
end

local roundWaiters = {}         -- readings of the Market waiting on a round that makes the store from the scans
local roundProgress = {}        -- and how far it is, told to them (the Market's bar)
local lastRefusedMb = nil       -- the pool the last round was refused at (nil once a round passes its gate)
local written = 0               -- groups written by rounds this UI load (MarketStore.Written)
---@return number|nil the add-on pool, MB, at which the last round was refused room (the Market's screen says why)
function MarketStore.RefusedMb()
    return lastRefusedMb
end
---@return boolean the store is being made from the scans (a round of every place under way for it)
function MarketStore.Making()
    return roundJob ~= nil and S ~= nil and (S.n == 0 or pass.why ~= nil)
end
local function RoundJob(forReading)
    local step, round = nil, nil
    local wholePass = pass.why
    -- (a round that makes the store from nothing, which a reading of the Market waits on, does not stop for that reading)
    local making = S.n == 0 or forReading == true
    local between = {}
    roundStop = nil
    scanSeenMidRound = false
    local evAt = ev
    ev = { landings = 0, others = 0, scans = 0, dropped = 0, added = 0, went = 0, sales = 0, freed = 0, changed = 0 }
    local Finder = GSL.Finder
    roundJob = GSL.Query.Enqueue({
        label = "the market store's round",
        -- (the bar along the top edge's word, and the table's blue bar on every tab, as the index's building and putting
        -- right had them: ProgressActions, TableActions' Screen:Work; told how far it is at every step below)
        busy = making and "Building prices" or "Updating prices",
        -- (a round that makes the store from nothing is the heaviest job there is, as the index's building was: the queue's
        -- pair of collections as it ends, one a frame, where the pool rose over it: QueryActions' Tidy)
        tidy = making,
        Step = GuardedStep("the round", function(_job, deadlineMs)
            if not step then
                step, round = MarketStore.RoundSteps({
                    at = GetTimeStamp(),
                    whole = wholePass ~= nil,
                    -- (scans came and went since the last round: the first batch reads them all, sameScans false)
                    stop = function()
                        local why = roundStop
                        if GSL.Scan.IsScanning() then
                            why = "a scan began"
                        elseif Finder.IndexHeld() then
                            why = "the Market's index is held"
                        elseif Finder.IsBuilding() then
                            why = "the Market's index is being built"
                        elseif Finder.ReadingWaits() and not making then
                            why = "a reading of the Market waits"
                            Finder.CollectBeforeBuilding()
                        end
                        return why
                    end,
                    -- (the design's 4.4: the first batch reads every scan's figures anew only where a scan came or went
                    -- since the last round; a sale or a listing bought or found is no such event)
                    sameScans = not scanEventSince,
                    -- (two collections between batches, one a step; the gate collects one a step too, never two in a
                    -- frame: console-0540.md F1)
                    collect = true,
                    gate = function()
                        return Finder.NoRoom(ROUND_ROOM_MB, true)
                    end,
                    between = function()
                        local pool = GSL.PoolMb()
                        between[#between + 1] = pool and string.format("%.2f", pool) or "?"
                    end,
                })
                roundState = round
            end
            MarketStore.SeePool(GSL.PoolMb(), "the market store's round")
            local done = step(deadlineMs)
            local fraction = round.fraction()
            GSL.Query.Progress(fraction)
            for _, fn in ipairs(roundProgress) do
                fn(fraction)
            end
            return done
        end),
        Done = GuardedDone("the round's end", function(_job, dropped)
            roundJob, roundState = nil, nil
            batchMarks = nil        -- (a round dropped mid-batch: review-3, F6)
            -- The readings waiting on this round are called whatever the bookkeeping below does: a throw there (caught by
            -- GuardedDone) once left the Market on its Reading text for ever (review-7b W2).
            local waiters = roundWaiters
            roundWaiters, roundProgress = {}, {}
            if round then
                written = written + (round.groups or 0)
            end
            GSL.SafeCall("MarketStoreRoundEnd", function()
            if aside then
                return
            end
            -- (a trader's results on screen judged again by the records just written, as through 0.54.1 the index's putting
            -- right ended: Deals.JudgeAgain; a page Back stopped a scan on, or one a scan Resumed, has its marks)
            if round and (round.groups or 0) > 0 and GSL.Deals and GSL.Deals.JudgeAgain then
                GSL.SafeCall("DealsJudgeAgain", GSL.Deals.JudgeAgain)
            end
            if round and round.phase == "done" and not scanSeenMidRound then
                scanEventSince = false
            end
            -- (the pass ends with the round that began with its marks; marks made meanwhile run as ordinary rounds:
            -- review-1 R8)
            if wholePass then
                pass.rounds = (pass.rounds or 0) + 1
            end
            if wholePass and round and round.phase == "done" and pass.why == wholePass then
                pass.why, pass.events = nil, nil
                S.at, S.all = GetTimeStamp(), nil
                -- (every record is of the deal rule and the averages as they stand now: the store's signature with them, so
                -- a store read with another is accepted from here: the design's 2.3, release (b))
                S.madeStamp = S.stamp or 0
                S.sig = U.Signature(GSL.Deals.Rule(), S.madeStamp)
                GSL.Log("store: the whole pass (%s) ended %.0f s after it began, in %d round(s) (a round ends early for a scan or a reading of the Market): every group re-worked; the store's figures are of now; the add-on pool %s MB",
                    wholePass, pass.beganMs and (GetGameTimeMilliseconds() - pass.beganMs) / 1000 or -1, pass.rounds or 0, GSL.PoolMb() and string.format("%.2f", GSL.PoolMb()) or "?")
                -- (more than an eighth of the groups empty: numbered again, the design's 2.8; counted by the renumbering's
                -- own first walk, not by this round alone, which may be the last of several: review-2 R2)
                do
                    local renumber = MarketStore.RenumberSteps()
                    pass.renumber = GSL.Query.Enqueue({
                        label = "the market store's renumbering",
                        Step = GuardedStep("the renumbering", function(_job2, deadlineMs2)
                            return renumber(deadlineMs2) ~= false
                        end),
                        Done = GuardedDone("the renumbering's end", function()
                            pass.renumber = nil
                            EnsureTick()
                        end),
                    })
                end
            end
            if round then
                lastRefusedMb = round.phase == "refused" and round.refusedMb or nil
                if round.phase == "refused" then
                    if refusals.n == 0 then
                        refusals.since = GetTimeStamp()
                    end
                    refusals.n = refusals.n + 1
                    if not refusals.said or refusals.n % 10 == 0 then
                        refusals.said = true
                        GSL.Log("store: round refused %d time(s) since %s: the add-on pool at %.2f MB is within %d MB of the limit; %d group(s) marked, the oldest mark made %s",
                            refusals.n, tostring(refusals.since), round.refusedMb, ROUND_ROOM_MB, marksCount, GSL.QueryUtils.Ago(firstMarkMs and (GetGameTimeMilliseconds() - firstMarkMs) / 1000 or 0))
                    end
                else
                    refusals.n, refusals.said = 0, false
                end
                local others = evAt.changed + evAt.went + evAt.added + evAt.sales + evAt.freed
                GSL.Log("store: round of %d landing(s) and %d other event(s): %d group(s) marked (scans %d, places dropped or freed %d, added %d, bought or gone %d, sales %d), %d new, %d unlisted, %d written empty%s; %d batch(es) of %d%s; the pool between batches %s",
                    evAt.landings, others, round.marked, evAt.landings, evAt.changed + evAt.freed, evAt.added, evAt.went, evAt.sales, #round.added, round.unlisted, round.empty,
                    round.olderPassed > 0 and GSL.Fmt(", %d listing(s) of older-form scans whose text the item list did not hold given its place", round.olderPassed) or "", round.batches, MarketStore.BATCH,
                    round.phase == "done" and "" or (round.phase == "stopped" and ("; ended at a batch's end: " .. tostring(round.stopped)) or ("; " .. tostring(round.phase))), #between > 0 and table.concat(between, ", ") or "-")
                if round.phase ~= "done" and round.phase ~= "refused" and round.phase ~= "stopped" then
                    -- (dropped mid-way: the marks stand; what was written is whole records; the texts marked wait for
                    -- the next walk, which is not made in this frame)
                    SaveMarksNow()
                end
            end
            if not MarksWait() then
                firstMarkMs = nil
            end
            MarketStore.RiseLine()
            EnsureTick()
            end)
            for _, fn in ipairs(waiters) do
                GSL.SafeCall("MarketStoreRoundWaiter", fn)
            end
        end),
    })
end

---The Market is on screen, or opened, while groups are marked (P3, the orchestrating chat's call of 2026-12-08 from
---James's rule, "each item can lazily be determined rather than the entire scan"): the round for those groups starts at
---once, with no quiet minute in front of it (that minute holds only while the Market is not shown); the rows on screen
---were re-worked first by the reading itself (Rework). Gated per batch as every round; a round refused at its gate waits
---for the next quiet minute (the design's 4.3), so a refusal is not tried again at every reading.
---@return boolean a round runs (begun now or already under way) whose end the Market can wait on
function MarketStore.WorkShown()
    -- (a landing's records still to be walked for their marks count as marks: the round queued now runs after that walk)
    local walking = markingJob ~= nil or walkRec ~= nil or walkHead <= walkTail
    if aside or not S or S.n == 0 or not (MarksWait() or walking) or lastRefusedMb or fillJob or pass.renumber then
        return false
    end
    if roundJob then
        return true
    end
    local Finder = GSL.Finder
    if not (MarketStore.Accepted() or pass.why) or GSL.Scan.IsScanning() or Finder.TscLoading() or Finder.IndexHeld() or Finder.IsBuilding() then
        return false
    end
    GSL.Query.RefreshStatsIfOld("the market store")
    RoundJob()
    return true
end

---@return integer the groups the store's rounds have written this UI load (the Market reads again where it moved)
function MarketStore.Written()
    return written
end

---A reading of the Market finds no record while scans are kept (MakeWanted): the store is made from the scans now, by the
---round path gated per batch, as the index was built for the first reading through 0.54.0; `onDone` once the round ends
---(the reading made again). A round already under way is waited on.
---@param onDone fun()
---@return boolean a round runs that will call onDone
function MarketStore.MakeNow(onDone, onProgress)
    local made = MarketStore.MakeWanted()
    if aside or not S or not (made or roundJob) then
        return false
    end
    roundWaiters[#roundWaiters + 1] = onDone
    if onProgress then
        roundProgress[#roundProgress + 1] = onProgress
    end
    if not roundJob then
        if not pass.why then
            pass.why, pass.events, pass.beganMs, pass.rounds = made, nil, GetGameTimeMilliseconds(), 0
            GSL.Log("store: %s: the records are made from the %d scan(s) kept by rounds of every place, gated per batch, for the Market's reading", made, #GSL.Finder.TraderIds())
        end
        GSL.Query.RefreshStatsIfOld("the market store")
        RoundJob(true)
    end
    return true
end

---A reading's judging at view (release (b); the probe's OrderRows, store4_probe.lua:1112-1140): the groups whose rows
---wait for their judging, the game asked about them by the reading, are re-worked now by a round of those groups alone
---(every other mark waits for its quiet minute), then moved in the kept orders where few enough wait, then `onDone` (the
---reading made again). Gated as a round is; a refusal or a throw still calls `onDone`, and the rows stand as they were.
---@param groups table<integer, true>
---@param onDone fun(round: table|nil)
---@return table job
function MarketStore.Rework(groups, onDone)
    for g in pairs(groups) do
        MarkGroup(g)
    end
    local step, round, move = nil, nil, nil
    local Finder = GSL.Finder
    local job = GSL.Query.Enqueue({
        label = "the market store's judging at view",
        urgent = true,      -- (the screen waits on it: QueryActions)
        Step = GuardedStep("the judging at view", function(_job, deadlineMs)
            if not step then
                step, round = MarketStore.RoundSteps({ at = GetTimeStamp(), groups = groups, sameScans = not scanEventSince,
                    gate = function()
                        return Finder.NoRoom(ROUND_ROOM_MB, true)
                    end })
            end
            if not move then
                if not step(deadlineMs) then
                    return false
                end
                move = GSL.MarketOrders and GSL.MarketOrders.MovePendSteps() or true
                return false
            end
            if move == true then
                return true
            end
            local r = move(deadlineMs)
            return r ~= false
        end),
        Done = GuardedDone("the judging at view's end", function(_job, _dropped)
            -- (the reading waiting on it is called first, whatever the pool's reading does: review-9 W7)
            GSL.SafeCall("MarketStoreReworkDone", onDone, round)
            MarketStore.SeePool(GSL.PoolMb(), "the market store's judging at view")
        end),
    })
    return job
end

-- one look a second, registered only while a mark or a fill waits
local ticking = false
local function Tick()
    local Finder = GSL.Finder
    MarketStore.SeePool(GSL.PoolMb(), nil)
    local Orders = GSL.MarketOrders
    if roundJob or fillJob or pass.renumber or (Orders and (Orders.Busy() or Orders.FingerprintBusy())) then
        return
    end
    local nowMs = GetGameTimeMilliseconds()
    local held = Finder.IndexHeld()
    if heldPlaces and not fillWanted and not Finder.IsBuilding() and not held then
        MarketStore.BuildEnded()     -- (a building let go before it ended: what it marked stands)
    end
    if fillWanted then
        if not (held and held.token == fillWanted) then
            fillWanted = nil
            MarketStore.BuildEnded()
        elseif not Finder.Busy() and GSL.Query.Pending() == 0 then
            fillWanted = nil
            FillJob(held)
            return
        else
            return
        end
    end
    if MarksWait() and not firstMarkMs then
        firstMarkMs = nowMs
    end
    -- Rounds run only while no index is held or built (the design's 5.1.3), on a store filled and taken as it stands, with
    -- no every-record mark (that waits for the next fill), a quiet minute after the last scan, 20 s after arrival, TSC
    -- read, and the queue free.
    -- (Every record marked (S.all) runs no whole pass; the groups marked one by one are still worked: review-2, R2.)
    -- (and the kept orders, made whole or moved, when no mark waits: MarketOrdersActions)
    -- (and TSC's fingerprint, once a UI load after TSC's table is read: MarketOrdersActions)
    local ordersWant = Orders and not MarksWait() and Orders.Wants()
    local fpWant = Orders and not MarksWait() and not ordersWant and Orders.FingerprintWants()
    -- (release (b): a store with no records while scans are kept is made from them by gated rounds of every place, one
    -- line; a store whose signature differs is read as it stands while its whole pass runs: the design's 2.3)
    local made = MarketStore.MakeWanted()
    -- (The store's signature is read last, past the waits that hold every round back: MarketStore.Accepted builds a
    -- string, 160 B a look, which through ee373edf every look made while the Market was busy or a scan under way: the
    -- second release gate's review of gsl-tsc-s1, F1. A store whose signature differs and has no whole pass running is
    -- let go by the first look made once those waits are over.)
    if not (S and (S.n > 0 or made) and (MarksWait() or ordersWant or fpWant or made)) then
        if ticking then
            ticking = false
            EVENT_MANAGER:UnregisterForUpdate(GSL.name .. "_MarketStore")
        end
        return
    end
    if held or Finder.Busy() or GSL.Scan.IsScanning() then
        return
    end
    if not (pass.why ~= nil or MarketStore.Accepted()) then
        if ticking then
            ticking = false
            EVENT_MANAGER:UnregisterForUpdate(GSL.name .. "_MarketStore")
        end
        return
    end
    if Finder.ReadingWaits() or Finder.TscLoading() or GSL.Query.Pending() > 0 then
        return
    end
    -- (P3: with the Market on screen the marks are worked at once and the Market read again under its rows as the round
    -- ends; the quiet minute below holds only while it is not shown)
    if MarksWait() and not lastRefusedMb and GSL.Table and GSL.Table.WorkStoreShown and GSL.Table.WorkStoreShown() then
        return
    end
    if (lastScanMs and nowMs - lastScanMs < QUIET_MS) or (arrivedMs and nowMs - arrivedMs < ARRIVAL_MS) then
        return
    end
    if ordersWant then
        Orders.Job()
        return
    end
    if fpWant then
        Orders.FingerprintJob()
        return
    end
    -- (the guilds' totals read first where they are old: the round's figures are of them, as a building's are)
    GSL.Query.RefreshStatsIfOld("the market store")
    if GSL.Query.Pending() > 0 then
        return
    end
    if made and not pass.why then
        pass.why, pass.events, pass.beganMs, pass.rounds = made, nil, GetGameTimeMilliseconds(), 0
        GSL.Log("store: %s: the records are made from the %d scan(s) kept by rounds of every place, gated per batch; the Market shows them once the first round ends", made, #Finder.TraderIds())
    end
    RoundJob()
end

---Release (b): the store holds no record while scans are kept (none saved yet, or the saved one refused at this load, or
---of another layout): it is made from the scans by the round path (the design's 2.3, "built from nothing through the round
---path, gated per batch"). Every scan forgotten leaves nothing to make.
---@return string|nil why
function MarketStore.MakeWanted()
    if not S or S.n > 0 or aside or #GSL.Finder.TraderIds() == 0 then
        return nil
    end
    return pass.why or (MarketStore.lastLoad == "unreadable" and "the saved store was refused at this load")
        or (MarketStore.lastLoad == "layout" and "the saved store was of another layout") or "no store saved yet"
end
MarketStore.TickForTests = Tick
---Tests: every mark worked now by one round, as the add-on's own round a quiet minute after the last scan event works it
---(the same options: sameScans only where no scan came or went since the last round).
function MarketStore.WorkMarksForTests()
    local round = nil
    MarketStore.WalkNow()       -- (a landing's records walked for their marks first, as the queue's marking job does)
    for _ = 1, 4 do
        if not (S and MarksWait()) then
            break
        end
        round = MarketStore.WorkMarksOnceForTests()
    end
    return round
end
function MarketStore.WorkMarksOnceForTests()
    local wholePass = pass.why
    local round = MarketStore.Round({ at = GetTimeStamp(), whole = wholePass ~= nil, sameScans = not scanEventSince })
    if round.phase == "done" then
        scanEventSince = false
        if wholePass and pass.why == wholePass then
            pass.why, pass.events = nil, nil
            S.at, S.all = GetTimeStamp(), nil
            S.madeStamp = S.stamp or 0
            S.sig = U.Signature(GSL.Deals.Rule(), S.madeStamp)
        end
    end
    return round
end
---The hitch bench: the phase a store job's next step is in (its steps timed by phase).
---@param label string a job's label
---@return string
function MarketStore.PhaseForTests(label)
    if label:find("fill", 1, true) then
        return fillState and tostring(fillState.phase) or "its first look"
    elseif label:find("round", 1, true) then
        if not roundState then
            return "its first look"
        end
        if roundState.phase == "batch" then
            return "batch: " .. (roundState.sub or "its begin")
        end
        return tostring(roundState.phase)
    end
    return ""
end
MarketStore.OnScansForTests = OnScans

local function TickGuarded()
    MarketStore.Call("the one-second look", Tick)
end
MarketStore.EnsureTickForOrders = function()
    EnsureTick()
end
EnsureTick = function()
    if not aside and not ticking and (MarksWait() or fillWanted or MarketStore.MakeWanted() or (GSL.MarketOrders and (GSL.MarketOrders.Wants() or GSL.MarketOrders.FingerprintWants()))) then
        ticking = true
        -- (guarded as every entry is: a throw sets the store aside, which unregisters this; through 5ab59a0 GSL.Guard
        -- logged an ERROR at every second: the release gate's S1)
        EVENT_MANAGER:RegisterForUpdate(GSL.name .. "_MarketStore", 1000, TickGuarded)
    end
end
OnAside = function()
    fillWanted = nil
    WalkNone()
    if ticking then
        ticking = false
        EVENT_MANAGER:UnregisterForUpdate(GSL.name .. "_MarketStore")
    end
end

---As the UI goes: the marks saved, the rise line.
function MarketStore.UiGoes()
    -- (a fill whose new store is in place but whose kept marks are not all re-applied yet: done now, so the marks saved
    -- are all of them: review-3, F1)
    if finishing then
        finishing.Abandon()
    end
    MarketStore.WalkNow()
    MarketStore.SaveMarks()
    if GSL.MarketOrders then
        GSL.MarketOrders.UiGoes()
    end
    MarketStore.RiseLine()
end

---At the add-on's load event: the saved store read, its line written (the design's 5.5.1).
function MarketStore.Initialize()
    poolAtLoad, loadedMs = GSL.PoolMb(), GetGameTimeMilliseconds()
    MarketStore.SeePool(poolAtFiles, nil)
    MarketStore.SeePool(poolAtLoad, nil)
    local why = MarketStore.Load()
    if why == "rule" or why == "stamp" then
        MarketStore.MarkAll(why == "rule" and "the deal rule differs" or "the averages moved")
    end
    local bytes = 0
    for _, b in ipairs(S.blocks) do
        bytes = bytes + #b
    end
    -- (gsl-save A3: the save line's figure for the store, its text and strings as read here.)
    MarketStore.loadedText = { bytes = bytes, strings = #S.blocks }
    GSL.Log("store: read %d group(s) in %d block(s) (%.0f KB of text), marks %d%s; signature %s; the add-on pool at %s MB (%s when its files ran)",
        S.n, #S.blocks, bytes / 1024, marksCount, S.all and ", every record marked" or "", why == "ok" and "ok" or ((why == "none saved yet" or why == "unreadable") and why or ("differs (" .. tostring(why) .. ")")),
        poolAtLoad and string.format("%.2f", poolAtLoad) or "?", poolAtFiles and string.format("%.2f", poolAtFiles) or "?")
    -- Release (b)'s switch (the design's 5.2): the Market reads the store by its kept orders, made and kept from the load on.
    if GSL.MarketOrders then
        GSL.MarketOrders.Want()
    end
    if rawget(_G, "EVENT_PLAYER_ACTIVATED") then
        EVENT_MANAGER:RegisterForEvent(GSL.name .. "_MarketStoreArrived", EVENT_PLAYER_ACTIVATED, function()
            arrivedMs = GetGameTimeMilliseconds()
        end)
    end
    EnsureTick()
end

GSL.MarketStore = MarketStore

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("MarketStoreActions")
end
