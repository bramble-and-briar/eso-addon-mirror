-- GuildSalesLedgerMarketOrdersActions.lua
-- The maintained Market store's kept orders (release (b), the design's 5.2 and 5.4 step 6; store-design/v4 design-v4.md,
-- the probe's BuildOrders/MoveOrders/OrderWalk, store4_probe.lua:942-1191): for each of the Market's 12 sorts
-- (FinderActions' TRADE_VALUE), the store's groups in that sort's order, score rising and ties by group number, 3 digits
-- a group, 599 a string (under 1,800 bytes, inside the store's alphabet), and the groups with no figure for that sort
-- apart, by group number. A reading of the Market walks one order from its end and stops at its rows: no walk of every
-- record (the design's 2.6: a sort 0.09-0.18 s console against 0.95-1.79 without).
--
-- Made whole once (no orders saved, or another store: a fill, a refused one) in steps, a sort a time, its scores read
-- and sorted by a merge sort in steps; then moved in place after every round: the round's groups leave their places
-- (found by their digits, string.find) and go back in by their new figures (two binary searches: the string, then the
-- place in it), only the strings they fall in made again. A round of more than MOVE_MOST groups makes them whole again
-- instead (as costly as a move of that many: the design's 6.3, orders moved 2.10-2.51 MiB, made whole 6.60). So the cost
-- of keeping them is in proportion to what a round re-worked (console-0540.md F1: a round's cost in proportion to what it
-- holds). Every step looks at its deadline; each sort is gated on room in the add-on pool first, and a refusal is logged.
--
-- What the orders cannot keep exactly: a figure that moves with the clock alone (the `sales` rank's pace tier, `age`)
-- moves no group in them until the group is re-worked or the 6-hour pass makes them whole again (the design's 4.5: the
-- clock's figures lag until that pass). The walk reads each group's figure as it stands, so a row's figures are always
-- the record's; only its place among equal-looking neighbours can lag.

local GSL = GuildSalesLedger
local U = GSL.MarketStoreUtils

-- The kept orders are switched off: Wants and Usable answer as for no orders, Moved keeps nothing, and the orders saved
-- are let go at load, so a reading of the Market walks every record (Finder.Trade). TSC's fingerprint, below, runs as
-- before: Want still switches it on.
local KEPT = false

local Orders = {}

local floor, find, sub = math.floor, string.find, string.sub
local W = 3                                 -- digits a group
local PER = U.PerString(W)                  -- groups a string (599: 1,797 bytes)
local DigitsAt = U.DigitsAt
local RUN = 16                              -- the merge sort's first runs, sorted by insertion
local MOVE_MOST = 30                        -- a round of more groups makes the orders whole again (see above: a move of 100
                                            -- allocated 7.26 MiB on the bench, the design's 2.10-2.51 for a round's move;
                                            -- 0.05 for one group; made whole 1.41 MiB, 16.4 console s in steps of 8.4 ms)
local ORDERS_ROOM_MB = 8                    -- asked before each sort is made or moved (6.60 MiB allocated by all 12 made whole, luajit: the design's 6.3)
local EVERY = 64                            -- items between two looks at the deadline

local function Late(deadlineMs)
    return GetGameTimeMilliseconds() >= deadlineMs
end

local NAMES = nil
---@return string[] the Market's sorts, by name (FinderActions' TRADE_VALUE)
local function Names()
    if not NAMES then
        NAMES = {}
        for name in pairs(GSL.Finder.TradeValue) do
            NAMES[#NAMES + 1] = name
        end
        table.sort(NAMES)
    end
    return NAMES
end
Orders.Names = Names

local ONE = {}
local function Code(g)
    ONE[1] = g
    return U.PackRange(ONE, 1, 1, W)
end
local function At(s, i)
    return DigitsAt(s, (i - 1) * W + 1, W)
end
local function Count(s)
    return floor(#s / W)
end

---The k-th group of an order's packed list (1-based over all its strings, every string but the last may hold fewer
---than PER after moves: walked string by string).
---@param strs string[]
---@return fun(): integer|nil a walker, rising
function Orders.Walker(strs)
    local k, i, s, n = 1, 0, strs[1], strs[1] and Count(strs[1]) or 0
    return function()
        while s do
            if i < n then
                i = i + 1
                return At(s, i)
            end
            k = k + 1
            s, i = strs[k], 0
            n = s and Count(s) or 0
        end
        return nil
    end
end

---The same, falling (from the last group).
function Orders.WalkerDown(strs)
    local k = #strs
    local s = strs[k]
    local i = s and Count(s) + 1 or 0
    return function()
        while s do
            if i > 1 then
                i = i - 1
                return At(s, i)
            end
            k = k - 1
            s = strs[k]
            i = s and Count(s) + 1 or 0
        end
        return nil
    end
end

-- A merge sort in steps over a[1..n] by `lt` (strict): runs of RUN sorted by insertion, then merged by passes into a
-- second array, a look at the deadline every 256 places. Returns false until done, then the sorted array.
local function SortSteps(a, n, lt, spare)
    local src, dst = a, spare or {}
    local width, i, runsDone = RUN, 1, false
    local lo, mid, hi, p, q, k
    return function(deadlineMs)
        local c = 0
        if not runsDone then
            while i <= n do
                local e = math.min(n, i + RUN - 1)
                for x = i + 1, e do
                    local v = src[x]
                    local y = x - 1
                    while y >= i and lt(v, src[y]) do
                        src[y + 1] = src[y]
                        y = y - 1
                    end
                    src[y + 1] = v
                end
                i = e + 1
                c = c + RUN
                if c >= 256 then
                    c = 0
                    if Late(deadlineMs) then
                        return false
                    end
                end
            end
            runsDone, i = true, 1
        end
        while true do
            if not p then
                if i > n then
                    src, dst = dst, src
                    width, i = width * 2, 1
                end
                if width >= n then
                    return src
                end
                lo, mid, hi = i, math.min(n, i + width - 1), math.min(n, i + 2 * width - 1)
                p, q, k = lo, mid + 1, lo
            end
            while k <= hi do
                if q > hi or (p <= mid and not lt(src[q], src[p])) then
                    dst[k] = src[p]
                    p = p + 1
                else
                    dst[k] = src[q]
                    q = q + 1
                end
                k = k + 1
                c = c + 1
                if c >= 256 then
                    c = 0
                    if Late(deadlineMs) then
                        return false
                    end
                end
            end
            p, i = nil, hi + 1
        end
    end
end
Orders.SortStepsForTests = SortSteps

local function PackSteps(list, n, into)
    local a = 1
    return function(deadlineMs)
        while a <= n do
            into[#into + 1] = U.PackRange(list, a, math.min(n, a + PER - 1), W)
            a = a + PER
            if Late(deadlineMs) then
                return a > n
            end
        end
        return true
    end
end

---The orders made whole from the store's records as they stand, in steps (the probe's BuildOrders, store4_probe.lua:959-975).
---@param gate fun(): number|nil the pool when there is no room (asked before each sort), nil to go on
---@return fun(deadlineMs: number): table|false|string the orders when made; false while it goes on; "refused" / "gone"
function Orders.BuildSteps(gate)
    local MS = GSL.MarketStore
    local S0 = MS.Saved()
    local view = MS.View()
    local names, TV = Names(), GSL.Finder.TradeValue
    local nG = S0.n
    local built = { sorts = {}, n = nG }
    local ni, phase, g = 1, "gate", 1
    local step, sorted
    -- (one list, one tail, one score table and one spare array for the merge, used again by every sort: made whole the
    -- 12 sorts allocated 8.76 MiB with a set of each a sort, luajit, against the design's 6.60)
    local list, tail, score, spare, nl, nt = {}, {}, {}, {}, 0, 0
    local function lt(x, y)
        local vx, vy = score[x], score[y]
        if vx ~= vy then
            return vx < vy
        end
        return x < y
    end
    return function(deadlineMs)
        while ni <= #names do
            if MS.Saved() ~= S0 then
                return "gone"
            end
            local name = names[ni]
            if phase == "gate" then
                local gv = gate and gate()
                if gv == "again" then
                    return false
                elseif gv then
                    return "refused"
                end
                nl, nt, g, phase = 0, 0, 1, "score"
            end
            if phase == "score" then
                local fn = TV[name]
                while g <= nG do
                    if MS.HasRecord(g) then
                        local v = fn(view, g)
                        if v == nil then
                            nt = nt + 1
                            tail[nt] = g
                        else
                            nl = nl + 1
                            list[nl] = g
                            score[g] = v
                        end
                    end
                    g = g + 1
                    if g % EVERY == 0 and Late(deadlineMs) then
                        return false
                    end
                end
                step, phase = SortSteps(list, nl, lt, spare), "sort"
            end
            if phase == "sort" then
                local r = step(deadlineMs)
                if not r then
                    return false
                end
                sorted = r
                if sorted ~= list then
                    list, spare = spare, list      -- (the merge ended in the spare array: the two change places)
                end
                local o = { asc = {}, n = nl, tail = {}, tn = nt }
                built.sorts[name] = o
                step, phase = PackSteps(sorted, o.n, o.asc), "pack"
            end
            if phase == "pack" then
                if not step(deadlineMs) then
                    return false
                end
                local o = built.sorts[name]
                step, phase = PackSteps(tail, o.tn, o.tail), "pack tail"
            end
            if phase == "pack tail" then
                if not step(deadlineMs) then
                    return false
                end
                sorted, step = nil, nil
                ni, phase = ni + 1, "gate"
                if Late(deadlineMs) then
                    return false
                end
            end
        end
        list, tail, score, spare = nil, nil, nil, nil
        return built
    end
end

-- Where (v, g) goes in an order's ascending strings: the string, and how many of its groups come before it. Two binary
-- searches; each kept group's figure read off its record (unchanged since it was placed, but for the clock's).
local function Place(strs, fn, view, v, g)
    local function Before(m)
        local vm = fn(view, m)
        if vm == nil then
            return true
        end
        if vm ~= v then
            return vm < v
        end
        return m < g
    end
    local lo, hi = 1, #strs
    -- the last string whose first group comes before (v, g); the first where none does
    local k = 1
    while lo <= hi do
        local mid = floor((lo + hi) / 2)
        if Before(At(strs[mid], 1)) then
            k, lo = mid, mid + 1
        else
            hi = mid - 1
        end
    end
    local s = strs[k]
    local a, b = 0, s and Count(s) or 0     -- groups 1..a come before; find the first that does not
    while a < b do
        local mid = floor((a + b + 1) / 2)
        if Before(At(s, mid)) then
            a = mid
        else
            b = mid - 1
        end
    end
    return k, a
end

local function PlaceTail(strs, g)
    local lo, hi, k = 1, #strs, 1
    while lo <= hi do
        local mid = floor((lo + hi) / 2)
        if At(strs[mid], 1) < g then
            k, lo = mid, mid + 1
        else
            hi = mid - 1
        end
    end
    local s = strs[k]
    local a, b = 0, s and Count(s) or 0
    while a < b do
        local mid = floor((a + b + 1) / 2)
        if At(s, mid) < g then
            a = mid
        else
            b = mid - 1
        end
    end
    return k, a
end

local function Insert(strs, k, a, code)
    local s = strs[k]
    if not s then
        strs[k] = code
        return
    end
    s = sub(s, 1, a * W) .. code .. sub(s, a * W + 1)
    if Count(s) > PER then
        local half = floor(Count(s) / 2) * W
        strs[k] = sub(s, 1, half)
        table.insert(strs, k + 1, sub(s, half + 1))
    else
        strs[k] = s
    end
end

local function Remove(strs, code)
    for k = 1, #strs do
        local s = strs[k]
        local at = 1
        while true do
            local p = find(s, code, at, true)
            if not p then
                break
            end
            if (p - 1) % W == 0 then
                s = sub(s, 1, p - 1) .. sub(s, p + W)
                if s == "" then
                    table.remove(strs, k)
                else
                    strs[k] = s
                end
                return true
            end
            at = p + 1
        end
    end
    return false
end

local function Copy(list)
    local c = {}
    for i = 1, #list do
        c[i] = list[i]
    end
    return c
end

---The orders moved in place for the groups a round re-worked (the probe's MoveFew, store4_probe.lua:1040-1096, by
---digits): each sort's lists copied (the strings themselves shared), the groups taken out and put back, then the sort
---put in place whole, so a reader or a UI going mid-way never meets a sort that lacks a group.
---@param O table the orders (S.orders)
---@param groups integer[] ascending, at most MOVE_MOST
---@param gate fun(): number|nil
---@return fun(deadlineMs: number): true|false|string
function Orders.MoveSteps(O, groups, gate)
    local MS = GSL.MarketStore
    local S0 = MS.Saved()
    local view = MS.View()
    local names, TV = Names(), GSL.Finder.TradeValue
    local codes = {}
    for i, g in ipairs(groups) do
        codes[i] = Code(g)
    end
    local ni, phase, j = 1, "gate", 1
    local asc, tail, n, tn, ins, tins, sc
    return function(deadlineMs)
        while ni <= #names do
            if MS.Saved() ~= S0 or S0.orders ~= O then
                return "gone"
            end
            local name = names[ni]
            local o = O.sorts[name]
            local fn = TV[name]
            if phase == "gate" then
                local gv = gate and gate()
                if gv == "again" then
                    return false
                elseif gv then
                    return "refused"
                end
                asc, tail, n, tn, j, phase = Copy(o.asc), Copy(o.tail), o.n, o.tn, 1, "out"
            end
            if phase == "out" then
                while j <= #groups do
                    if Remove(asc, codes[j]) then
                        n = n - 1
                    elseif Remove(tail, codes[j]) then
                        tn = tn - 1
                    end
                    j = j + 1
                    if Late(deadlineMs) then
                        return false
                    end
                end
                ins, tins, sc, j, phase = {}, {}, {}, 1, "score"
            end
            if phase == "score" then
                while j <= #groups do
                    local g = groups[j]
                    if MS.HasRecord(g) then
                        local v = fn(view, g)
                        if v == nil then
                            tins[#tins + 1] = g
                        else
                            ins[#ins + 1] = g
                            sc[g] = v
                        end
                    end
                    j = j + 1
                    if j % 16 == 0 and Late(deadlineMs) then
                        return false
                    end
                end
                j, phase = 1, "in"
            end
            if phase == "in" then
                while j <= #ins do
                    local g = ins[j]
                    local k, a = Place(asc, fn, view, sc[g], g)
                    Insert(asc, k, a, Code(g))
                    n = n + 1
                    j = j + 1
                    if Late(deadlineMs) then
                        return false
                    end
                end
                j, phase = 1, "in tail"
            end
            if phase == "in tail" then
                while j <= #tins do
                    local g = tins[j]
                    local k, a = PlaceTail(tail, g)
                    Insert(tail, k, a, Code(g))
                    tn = tn + 1
                    j = j + 1
                end
                O.sorts[name] = { asc = asc, n = n, tail = tail, tn = tn }
                asc, tail, ins, tins, sc = nil, nil, nil, nil, nil
                ni, phase = ni + 1, "gate"
                if Late(deadlineMs) then
                    return false
                end
            end
        end
        return true
    end
end

---Whether a saved store's orders can be read: every sort there, every text inside the store's byte alphabet and a whole
---number of groups, each count its strings', the moves waiting a list of such texts (MarketStoreActions' TextsFail, the
---check the store's own lists pass at load). Group numbers in range and each once in a sort are checked in steps by the
---orders' first job (VerifySteps: 218,000 groups at his scale are too many for the load's frame). nil where they hold.
---@param O table|nil
---@return string|nil
function Orders.Why(O)
    local TextsFail = GSL.MarketStore.TextsFail
    if type(O) ~= "table" or type(O.sorts) ~= "table" then
        return "none"
    end
    for _, name in ipairs(Names()) do
        local o = O.sorts[name]
        if type(o) ~= "table" then
            return name .. ": missing"
        end
        for _, part in ipairs({ { o.asc, o.n, "asc" }, { o.tail, o.tn, "tail" } }) do
            local strs, want = part[1], part[2]
            local bad = TextsFail(strs, W, name .. " " .. part[3])
            if bad then
                return bad
            end
            local got = 0
            for k = 1, #strs do
                got = got + Count(strs[k])
            end
            if got ~= want then
                return name .. ": counts " .. tostring(want) .. ", holds " .. got
            end
        end
    end
    if O.pend ~= nil then
        local bad = TextsFail(O.pend, W, "pending moves")
        if bad then
            return bad
        end
    end
    return nil
end

---Each sort's groups in 1..nG and each once (across its two lists), in steps: the saved orders' check the load leaves to
---the orders' first job (review-1 R3). Returns false while it goes on, then nil where they hold, else why.
---@return fun(deadlineMs: number): string|false|nil
local function VerifySteps(O, nG)
    local names = Names()
    local seen = {}
    local ni, part, walk, c = 1, 1, nil, 0
    return function(deadlineMs)
        while ni <= #names do
            local o = O.sorts[names[ni]]
            walk = walk or Orders.Walker(part == 1 and o.asc or o.tail)
            while true do
                local g = walk()
                if g == nil then
                    break
                end
                if g < 1 or g > nG then
                    return names[ni] .. ": group " .. g .. " past the store's " .. nG
                end
                if seen[g] == ni then
                    return names[ni] .. ": group " .. g .. " twice"
                end
                seen[g] = ni
                c = c + 1
                if c % 256 == 0 and Late(deadlineMs) then
                    return false
                end
            end
            walk = nil
            if part == 1 then
                part = 2
            else
                part, ni = 1, ni + 1
            end
        end
        return nil
    end
end

-- ---------------------------------------------------------------- the job: made whole or moved, as the store asks

local pend, pendN = {}, 0         -- groups re-worked whose places in the orders wait for a move (a set)
local pendOf = nil                -- the store they are of (a fill or an emptying puts another in hand)
local job, jobState = nil, nil
local whole = false               -- a round of more than MOVE_MOST groups: made whole again rather than moved
local verify = false              -- the saved orders' groups wait for their check (VerifySteps)
local refusals = { n = 0, retryMs = nil }   -- the gate's refusals in a row, and when the next try may come
local RETRY_MS = 60000            -- a refused job is tried again after this long (review-1 R4)

-- A making or a check that stopped for a reading of the Market (review-9 F1): its steps as they stood, taken up again by
-- the next job where the store is the same, its numbering the same and no record was re-worked since (Orders.Moved).
local paused = nil

local function Reset(S)
    pend, pendN, whole, verify, pendOf = {}, 0, false, false, S
    paused = nil
end

---After a round: its groups' places in the orders wait for a move (MarketStoreActions' round, at its end).
---@param set table<integer, true>
---@param added integer[]|nil
function Orders.Moved(set, added)
    if not KEPT then
        return
    end
    paused = nil        -- (records were re-worked: a making stopped mid-way sorted by figures that may have moved)
    if pendOf ~= GSL.MarketStore.Saved() then
        Reset(GSL.MarketStore.Saved())
    end
    for g in pairs(set or {}) do
        if not pend[g] then
            pend[g], pendN = true, pendN + 1
        end
    end
    for _, g in ipairs(added or {}) do
        if not pend[g] then
            pend[g], pendN = true, pendN + 1
        end
    end
    if pendN > MOVE_MOST then
        whole = true
    end
end

-- Whether the Market reads by the orders (release (b)): until then neither the orders nor TSC's fingerprint is made
-- (in (a') a fresh index is built each session and the store is filled from it: both would be work no reader reads).
-- Release (b)'s switch (step 7) wants them from the load on.
local wanted = false
---The Market reads by the kept orders from here (release (b)'s switch; golden (j), (e2), (h), (T)).
function Orders.Want()
    wanted = true
    GSL.MarketStore.EnsureTickForOrders()
end

---@return boolean the orders want work (none for this store, its saved ones unchecked, or moves waiting)
function Orders.Wants()
    local S = GSL.MarketStore.Saved()
    if not KEPT or not wanted or not S or S.n == 0 then
        return false
    end
    if pendOf ~= S then
        Reset(S)
    end
    if refusals.retryMs and GetGameTimeMilliseconds() < refusals.retryMs then
        return false
    end
    return S.orders == nil or whole or verify or pendN > 0
end

function Orders.Busy()
    return job ~= nil
end

---The orders of the store as they stand (nil until made): for the Market's reading (release (b)'s switch) and tests.
function Orders.Of()
    local S = GSL.MarketStore.Saved()
    return S and S.orders or nil
end

local function PendList()
    local list = {}
    for g in pairs(pend) do
        list[#list + 1] = g
    end
    table.sort(list)
    return list
end

---At load (MarketStoreActions' Load, after the store is accepted, under a pcall that lets the orders go, never the
---store): the saved orders taken or let go, and the moves saved as the UI went taken up.
---@param S table
function Orders.Loaded(S)
    Reset(S)
    if not KEPT then
        S.orders = nil      -- (no longer saved: derived from the records, nothing collected is in it)
        return
    end
    if S.orders == nil then
        return
    end
    local why = Orders.Why(S.orders)
    if why then
        GSL.Log("store: the kept orders saved cannot be read (%s): made whole again from the records in steps (nothing collected is touched)", why)
        S.orders = nil
        return
    end
    for _, s in ipairs(S.orders.pend or {}) do
        for i = 1, Count(s) do
            local g = At(s, i)
            if not pend[g] then
                pend[g], pendN = true, pendN + 1
            end
        end
    end
    S.orders.pend = nil
    verify = true
    if pendN > MOVE_MOST then
        whole = true
    end
end

---As the UI goes: the moves still waiting saved with the orders (3 digits a group), so the next load moves them first;
---orders a making was to replace are let go (made whole at the next load). A job under way leaves `pend` and `whole` as
---they were until it ends whole, so what it was doing is saved too (review-1 R2).
function Orders.UiGoes()
    local S = GSL.MarketStore.Saved()
    if not S or not S.orders or pendOf ~= S then
        return
    end
    if whole or (jobState and jobState.making) then
        S.orders = nil
    elseif pendN > 0 then
        local list = PendList()
        S.orders.pend = U.Pack(list, #list, W)
    end
end

---A store replaced or emptied (a fill, a refused store): the moves waiting were of the store before.
function Orders.Forget()
    Reset(nil)
end

---The job (MarketStoreActions' one-second look starts it when the orders want work and no round or fill runs): the saved
---orders checked, else made whole, else moved. `pend` and `whole` are cleared only when it ends whole.
---A making or a check gives way to a reading of the Market at its next step (review-9 F1: the queue runs its jobs in
---order, and a Market opened while the orders were made whole sat on "Reading" behind the rest of the making, est. 20 to
---25 s at 18,400 groups; the orders are made whole after every round of more than MOVE_MOST groups, so after nearly
---every trader scanned). The job ends there with its steps kept (`paused`), the reading walks every record, and the
---one-second look starts the job again once the queue is free: it goes on where it stood, or from the start where a
---record was re-worked meanwhile.
function Orders.Job()
    if job then
        return
    end
    local MS = GSL.MarketStore
    local S = MS.Saved()
    local Finder = GSL.Finder
    local task = (verify and S.orders and "check") or ((S.orders == nil or whole) and "make") or "move"
    local making = task == "make"
    local ctx = paused
    paused = nil
    if ctx and not (ctx.S == S and ctx.task == task and ctx.token == MS.Token()) then
        ctx = nil
    end
    if not ctx then
        ctx = { S = S, task = task, token = MS.Token(), startedMs = GetGameTimeMilliseconds(), pool0 = GSL.PoolMb(), stops = 0, collected = 0, refusedMb = nil }
        local made = ctx
        -- before each sort: room in the add-on pool, one collection a step at most before a refusal (never two in a
        -- frame: console-0540.md F1), then refused
        local gate = function()
            made.refusedMb = Finder.NoRoom(ORDERS_ROOM_MB, true)
            if made.refusedMb and made.collected < 2 then
                made.collected = made.collected + 1
                GSL.Query.Collect(1)
                return "again"
            end
            if not made.refusedMb then
                made.collected = 0
            end
            return made.refusedMb
        end
        ctx.groups = task == "move" and PendList() or nil
        ctx.step = (task == "check" and VerifySteps(S.orders, S.n)) or (making and Orders.BuildSteps(gate)) or Orders.MoveSteps(S.orders, ctx.groups, gate)
    end
    local groups, step = ctx.groups, ctx.step
    local result, gaveWay = nil, false
    jobState = { making = making, task = task, n = groups and #groups or S.n }
    job = GSL.Query.Enqueue({
        label = "the market store's kept orders",
        Step = MS.GuardedStep("the kept orders", function(_job, deadlineMs)
            if task ~= "move" and Finder.ReadingWaits() then
                gaveWay = true
                return true
            end
            local r = step(deadlineMs)
            if r == false then
                return false
            end
            result = r == nil and "checked" or r
            return true
        end),
        Done = MS.GuardedDone("the kept orders' end", function(_job, dropped)
            job, jobState = nil, nil
            if MS.Saved() ~= S then
                return
            end
            if gaveWay and not dropped then
                -- (`whole`, `verify` and a nil `S.orders` stand as they were: the orders still want this work, no reading
                -- walks them meanwhile, Orders.Usable, and a UI going now saves what it would have saved before the job)
                ctx.stops = ctx.stops + 1
                paused = ctx
                MS.EnsureTickForOrders()
                return
            end
            local secs = (GetGameTimeMilliseconds() - ctx.startedMs) / 1000
            if task == "check" then
                if result == "checked" then
                    verify = false
                elseif type(result) == "string" and result ~= "gone" then
                    verify = false
                    S.orders = nil
                    GSL.Log("store: the kept orders saved fail their check (%s): made whole again from the records in steps (nothing collected is touched)", result)
                end
                MS.EnsureTickForOrders()
                return
            end
            local ok = (making and type(result) == "table") or (not making and result == true)
            if ok then
                if making then
                    S.orders = result
                    -- (no round runs while this job does, and one that ran while it stood stopped for a reading let its
                    -- steps go, Orders.Moved: what waited is in what was made)
                    pend, pendN, whole, verify = {}, 0, false, false
                else
                    for _, g in ipairs(groups) do
                        if pend[g] then
                            pend[g], pendN = nil, pendN - 1
                        end
                    end
                end
                refusals.n, refusals.retryMs = 0, nil
                GSL.Log("store: the kept orders %s for %d group(s) in %.1f s%s; the add-on pool %s -> %s MB", making and "made whole" or "moved",
                    making and S.n or #groups, secs, ctx.stops > 0 and GSL.Fmt(" (stopped %d time(s) for a reading of the Market and taken up again)", ctx.stops) or "",
                    ctx.pool0 and string.format("%.2f", ctx.pool0) or "?", GSL.PoolMb() and string.format("%.2f", GSL.PoolMb()) or "?")
            elseif result == "refused" then
                -- one line at the first refusal of a streak, then every 10th; tried again a minute later (review-1 R4)
                refusals.n = refusals.n + 1
                refusals.retryMs = GetGameTimeMilliseconds() + RETRY_MS
                if refusals.n == 1 or refusals.n % 10 == 0 then
                    GSL.Log("store: the kept orders %s refused %d time(s) in a row: the add-on pool at %.2f MB is within %d MB of the limit; tried again in %d s",
                        making and "made whole" or "moved", refusals.n, ctx.refusedMb or -1, ORDERS_ROOM_MB, RETRY_MS / 1000)
                end
            end
            MS.RiseLine()
            MS.EnsureTickForOrders()
        end),
    })
end

---The moves waiting, made now in steps where they are few (MOVE_MOST at most) and the orders are checked and whole: for a
---reading's judging at view (MarketStoreActions' Rework), so the reading made again walks the orders. Nil where the
---one-second look's job is the one to do it (many waiting, a making or a check due, a job under way).
---@return fun(deadlineMs: integer): boolean|nil step (true when moved, the moves cleared)
function Orders.MovePendSteps()
    local S = GSL.MarketStore.Saved()
    if job or not (wanted and S and S.orders and pendOf == S) or verify or whole or pendN == 0 or pendN > MOVE_MOST then
        return nil
    end
    local groups = PendList()
    local gate = function()
        return GSL.Finder.NoRoom(ORDERS_ROOM_MB, true)
    end
    local step = Orders.MoveSteps(S.orders, groups, gate)
    return function(deadlineMs)
        if GSL.MarketStore.Saved() ~= S or job then
            return true
        end
        local r = step(deadlineMs)
        if r == false then
            return false
        end
        if r == true then
            for _, g in ipairs(groups) do
                if pend[g] then
                    pend[g], pendN = nil, pendN - 1
                end
            end
        end
        return true
    end
end

---Tests: the orders made whole at once, into a table of their own (the reference the moved orders are held to: golden (j)).
function Orders.BuildNowForTests()
    local step = Orders.BuildSteps(nil)
    while true do
        local r = step(GetGameTimeMilliseconds() + 1e9)
        if r ~= false then
            return r
        end
    end
end

---@return boolean, integer, string|nil every sort's lists equal, how many differ, the first that does
function Orders.Equal(A, B)
    local diff, first = 0, nil
    for _, name in ipairs(Names()) do
        local a, b = A and A.sorts[name], B and B.sorts[name]
        local same = a ~= nil and b ~= nil and a.n == b.n and a.tn == b.tn
        if same then
            for _, part in ipairs({ "asc", "tail" }) do
                local wa, wb = Orders.Walker(a[part]), Orders.Walker(b[part])
                while true do
                    local x, y = wa(), wb()
                    if x ~= y then
                        same = false
                        break
                    end
                    if x == nil then
                        break
                    end
                end
            end
        end
        if not same then
            diff = diff + 1
            first = first or name
        end
    end
    return diff == 0, diff, first
end

---The groups of a kept order in a reading's order, one a call (the probe's OrderWalk, store4_probe.lua:1141-1191, as a
---cursor): rising, the order from its start; falling, from its end, a run of equal figures read in rising group order as
---an index's ties are (FinderActions' Better); then the groups with no figure, by group number. A reading of the Market
---takes as many as a frame allows and goes on in the next (the handover's open item: `Orders.Walk` read an order in one
---loop, every group of a sparse tick in one frame).
---A call answers a group; `false` where it has read GATHER figures of a run of equal ones and has more of the run to
---read: the caller looks at its deadline and calls again (review-7b C1: a falling `sales` or `count` gathered its whole
---run in one call, 1,567 to 1,651 figure reads on the 1,800-group fixture and ten times that at 18,000 groups, est. of
---the order of a second in one console frame); nil at the end; and nil, true once the orders no longer stand (moved,
---made whole again or dropped under the reading: review-7b C2), when the caller walks every record instead.
---@param O table the orders (Orders.Usable's)
---@param name string a sort
---@param down boolean
---@return fun(): integer|false|nil, boolean|nil
Orders.GATHER = 25      -- figure reads a call of a falling cursor makes at most (a record's figure decoded each: about 1 ms console)
function Orders.Cursor(O, name, down)
    local o = O.sorts[name] or O.sorts.margin
    local TV = GSL.Finder.TradeValue
    local fn = TV[name] or TV.margin
    local view = GSL.MarketStore.View()
    local tail = nil
    local Usable = Orders.Usable
    if not down then
        local nextG = Orders.Walker(o.asc)
        return function()
            if Usable() ~= O then
                return nil, true
            end
            if not tail then
                local g = nextG()
                if g then
                    return g
                end
                tail = Orders.Walker(o.tail)
            end
            return tail()
        end
    end
    -- falling: a run of equal figures gathered, then handed out rising
    local nextG = Orders.WalkerDown(o.asc)
    local ahead = nextG()
    local run, m = {}, 0
    local gathering, v = false, nil
    return function()
        if Usable() ~= O then
            return nil, true
        end
        if tail then
            return tail()
        end
        if m == 0 or gathering then
            local reads = 0
            if not gathering then
                if not ahead then
                    tail = Orders.Walker(o.tail)
                    return tail()
                end
                v = fn(view, ahead)
                m, run[1] = 1, ahead
                ahead = nextG()
                gathering, reads = true, 1
            end
            while ahead and fn(view, ahead) == v do
                m = m + 1
                run[m] = ahead
                ahead = nextG()
                reads = reads + 1
                if reads >= Orders.GATHER then
                    return false
                end
            end
            gathering = false
        end
        local g = run[m]
        run[m] = nil
        m = m - 1
        return g
    end
end

---The orders a reading of the Market may walk: made, checked, of the store in hand, with no move waiting; else nil, and
---the reading walks every record (review-2 R4: the saved orders were handed out before their check had run, and a group
---past the count could be read).
---@return table|nil
function Orders.Usable()
    local S = GSL.MarketStore.Saved()
    if not (KEPT and wanted and S and S.orders and pendOf == S) or verify or whole or pendN > 0 or (jobState and jobState.making) then
        return nil
    end
    return S.orders
end

---The groups a reading shows by a kept order, walked whole in one go (tests: golden (e2)); nil where no order is usable.
---@param name string a sort
---@param down boolean
---@param limit integer
---@param matches fun(g: integer): boolean
---@return integer[] groups, integer walked
function Orders.Walk(name, down, limit, matches)
    local O = Orders.Usable()
    if not O then
        return {}, 0
    end
    local ids, walked = {}, 0
    local nextG = Orders.Cursor(O, name, down)
    while #ids < limit do
        local g = nextG()
        if g == nil then
            break
        end
        if g then       -- (false: a run of equal figures still being gathered; called again)
            walked = walked + 1
            if matches(g) then
                ids[#ids + 1] = g
            end
        end
    end
    return ids, walked
end

---Whether a group is let through by a reading's ticks, prices, words and seen-within (FinderActions' Finder.Trade
---Matches, read off the store's records; categories are asked of the game where a row would be shown, as there).
---@param spec table Finder.Trade's
---@param rule table Deals.Rule's
---@param now integer
---@return fun(g: integer): boolean
function Orders.Matcher(spec, rule, now)
    local Finder, FinderUtils, DealsUtils, QueryUtils = GSL.Finder, GSL.FinderUtils, GSL.DealsUtils, GSL.QueryUtils
    local ask = Finder.TradeAsk(spec, rule)
    local wanted, anyKind, minTier, prices, patterns = ask.wanted, ask.anyKind, ask.minTier, ask.prices, ask.patterns
    local held = GSL.MarketStore.View()
    return function(item)
        if held.count[item] < 1 then
            return false
        end
        if patterns and not QueryUtils.ItemMatches(held.text[item], patterns) then
            return false
        end
        if spec.seenWithin and (Finder.SeenOf(held, item) or 0) < now - spec.seenWithin then
            return false
        end
        local estimate, sold = held.est[item], held.sales[item]
        if anyKind then
            if wanted.deal and not ((Finder.DealOf(held, item) ~= nil or FinderUtils.Unjudged(held, item)) and (minTier == 0 or DealsUtils.Tier(held.pace and held.pace[item], now) >= minTier)) then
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
            local each, _stack, _trader, _margin, _price, goes = Finder.RepOf(held, item)
            if not FinderUtils.InBands(goes or each, prices) then
                return false
            end
        end
        return true
    end
end

-- ---------------------------------------------------------------- the TSC fingerprint (the design's 3)
-- TSC Price Fetcher's table can change between sessions (its add-on updated): today's index took the new table because
-- it was built each session; the store keeps its figures. So once a UI load, after TSC's table is read, TSC's answers
-- are folded into one number in steps (a look at the deadline every 64 items) and saved with the store; where it differs
-- from the one saved, every group is marked for a whole pass (MarketStore.WholePass).
-- What is folded is TSC's alone, never the store's (review-1 R1: folded over the store's groups, a round that met a new
-- item changed it and started a whole pass with TSC untouched): its reference date and installed version, and its two
-- averages for FP_ITEMS items of the one item list, chosen at the first reading and saved with it (SampleIds), so every
-- later UI load reads the same items.
local FP_MOD = 2147483629           -- (a prime under 2^31: every step's figure stays an exact whole number in a double)
local FP_ITEMS = 4000               -- (about 0.25 s console at the bench's 1,123 ms for 18,200 groups: an estimate)
local fp = { of = nil, job = nil }      -- `of`: the store whose fingerprint this UI load has read (a fill puts another in hand)

local function Fold(h, v)
    v = v and floor(v * 100 + 0.5) % FP_MOD or 7
    return (h * 33 + v + 1) % FP_MOD
end

---The items read: saved with the fingerprint (`tscIds`, 4 digits an item: its id x 8 + its quality), so the next UI
---load reads the same items whatever the item list became (review-2 R1: a place freed and given to a new item changed
---the sample); the first time, the first FP_ITEMS texts of the item list.
---@return integer[] ids
local function SampleIds(S)
    local ids = {}
    local strs = S.tscIds
    if type(strs) == "table" and GSL.MarketStore.TextsFail(strs, 4, "TSC's items") == nil then
        local per = U.PerString(4)
        local n = 0
        for _, s in ipairs(strs) do
            n = n + floor(#s / 4)
        end
        for i = 1, n do
            ids[i] = U.NumberAt(strs, i, 4, per)
        end
        return ids
    end
    S.tsc, S.tscIds = nil, nil
    local dict, StoreUtils = GSL.Store.Dict(), GSL.StoreUtils
    for q = 1, #dict do
        local text = dict[q]
        if type(text) == "string" then
            local key, quality = StoreUtils.ReadItem(text)
            local itemId = key and tonumber(string.match(key, "^(%d+)"))
            if itemId and itemId < 8000000 then
                ids[#ids + 1] = itemId * 8 + (quality or 0) % 8
                if #ids >= FP_ITEMS then
                    break
                end
            end
        end
    end
    return ids
end

---@param ids integer[] items as SampleIds gives them
---@return fun(deadlineMs: number): number|false|string the fingerprint when read; "gone" where the store changed
function Orders.FingerprintSteps(ids)
    local MS = GSL.MarketStore
    local S0 = MS.Saved()
    local Tsc = GSL.Tsc
    local api = rawget(_G, "TSCPriceDataAPI")
    local version = Tsc.Installed and Tsc.Installed() or nil
    local h = Fold(Fold(0, type(api) == "table" and tonumber(api.referenceDate) or nil), version)
    local q = 1
    return function(deadlineMs)
        if MS.Saved() ~= S0 then
            return "gone"
        end
        while q <= #ids do
            local v = ids[q]
            local exact, wholeAvg = Tsc.Averages(floor(v / 8), v % 8, nil)
            h = Fold(Fold(h, exact), wholeAvg)
            q = q + 1
            if q % EVERY == 0 and Late(deadlineMs) then
                return false
            end
        end
        return h
    end
end

---@return boolean the fingerprint is to be read in this UI load (once, after TSC's table is read)
function Orders.FingerprintWants()
    local S = GSL.MarketStore.Saved()
    return wanted and fp.of ~= S and not fp.job and S ~= nil and S.n > 0 and GSL.Tsc ~= nil and not GSL.Finder.TscLoading()
end

---The fingerprint's job: read in steps, set beside the one saved, saved; a difference marks every group.
function Orders.FingerprintJob()
    local MS = GSL.MarketStore
    local S = MS.Saved()
    local ids = SampleIds(S)
    local count = #ids
    local step = Orders.FingerprintSteps(ids)
    local result, startedMs = nil, GetGameTimeMilliseconds()
    fp.job = GSL.Query.Enqueue({
        label = "the market store's TSC fingerprint",
        Step = MS.GuardedStep("the TSC fingerprint", function(_job, deadlineMs)
            local r = step(deadlineMs)
            if r == false then
                return false
            end
            result = r
            return true
        end),
        Done = MS.GuardedDone("the TSC fingerprint's end", function()
            fp.job = nil
            if type(result) ~= "number" or MS.Saved() ~= S then
                return      -- (dropped, or another store in hand: read again at the next look)
            end
            fp.of = S
            local was = S.tsc
            S.tsc, S.tscN = result, nil
            if S.tscIds == nil then
                S.tscIds = U.Pack(ids, count, 4)
            end
            local secs = (GetGameTimeMilliseconds() - startedMs) / 1000
            if was == nil then
                GSL.Log("store: TSC's averages for %d item(s) read in %.1f s: the first fingerprint, saved", count, secs)
            elseif was == result then
                GSL.Log("store: TSC's averages for %d item(s) read in %.1f s: the same as saved", count, secs)
            else
                GSL.Log("store: TSC's averages for %d item(s) read in %.1f s: changed since they were saved (TSC's table was updated): every group marked", count, secs)
                MS.WholePass("TSC's table changed")
            end
            MS.EnsureTickForOrders()
        end),
    })
end

function Orders.FingerprintBusy()
    return fp.job ~= nil
end

---Tests: the fingerprint read again (a new UI load).
function Orders.FingerprintAgainForTests()
    fp.of = nil
end

---The one-second look's phase of the job (the hitch bench's steps by phase).
function Orders.PhaseForTests()
    return jobState and (jobState.making and "made whole" or "moved") or "its first look"
end

GSL.MarketOrders = Orders

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("MarketOrdersActions")
end
