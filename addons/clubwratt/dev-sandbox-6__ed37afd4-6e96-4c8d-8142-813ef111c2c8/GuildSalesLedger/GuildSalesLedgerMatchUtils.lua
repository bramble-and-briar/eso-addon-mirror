-- GuildSalesLedgerMatchUtils.lua: the player's own sales matched to his purchases (pure). gsl-trades, card 2.
--
-- The owner, 2026-12-07: "It would be nice if we could also determine my own past sales, maybe correlate it to the
-- purchases or whatever, so I can see my history of flipping things, and I can see what I bought but haven't listed yet
-- too." For one item key, sales in time order take units from the open purchases bought before the sale, oldest first
-- (the plan's D4 and section 5). It is an estimate: he also sells what he farmed and uses what he bought.
--
-- Its inputs are lists the caller hands in, read nowhere else: the purchases and the own sales as columns (NewColumns,
-- Add: one array a figure, so 12,000 records cost four arrays, not 12,000 tables), his current listings as records
-- with when each was put up (Listings), and the keep share (what a sale leaves after fees; the caller passes the ledger's one figure,
-- DealsUtils.DEFAULT_KEEP_SHARE, as Finder does). It asks the game nothing, reads no saved variable and changes none of
-- its inputs. A sale's net is DealsUtils.Net's, a percent DealsUtils.Return's: one writer a figure.
local GSL = GuildSalesLedger
local QueryUtils = GSL.QueryUtils
local DealsUtils = GSL.DealsUtils
local ListedUtils = GSL.ListedUtils

local MatchUtils = {}

-- A purchase's state, from its units left and the units of his current listings of its key given to it.
-- Gone: every unit not sold left his hands by a road the journal never sees (Match's `held`, gsl-trades2).
MatchUtils.STATE = { SOLD = "sold", LISTED = "listed", PART = "part", UNLISTED = "unlisted", GONE = "gone" }
local SOLD, LISTED, PART, UNLISTED, GONE = "sold", "listed", "part", "unlisted", "gone"
MatchUtils.STATE_WORDS = { sold = "Sold", listed = "Listed", part = "Part Listed", unlisted = "Not Listed", gone = "Gone" }

local Round = QueryUtils.Round
local min, sort = math.min, table.sort

---@return table columns { key = string[], units = integer[], price = integer[], time = integer[], n = integer }
function MatchUtils.NewColumns()
    return { key = {}, units = {}, price = {}, time = {}, n = 0 }
end

---One record onto the end of the columns, in any order (the matching puts them in time order itself). A record whose
---item has no key (`Trades.ItemAt` names none for a place freed or saved out of shape) is refused, so the caller keeps
---no row for it: the matching compares keys and one with none would stop it.
---@param columns table NewColumns'
---@param key string the item's key (Item.KeyOfLink's, as the journal and the listings hold it)
---@param units integer
---@param price integer gold for the units together
---@param time integer
---@return boolean added
function MatchUtils.Add(columns, key, units, price, time)
    if type(key) ~= "string" then
        return false
    end
    local n = columns.n + 1
    columns.key[n], columns.units[n], columns.price[n], columns.time[n], columns.n = key, units, price, time, n
    return true
end

---His running listings over every guild's record (`listed.guilds`) as records (NewColumns'): a listing's units, the
---gold asked for them and when it was put up (its expiry less a listing's 30 days, FinderUtils.ListedAt's reckoning: a
---listing taken down and put up anew is of its last posting). Match gives a listing only the units of purchases bought
---at or before that time (gsl-tradesdbg).
---@param guilds table|nil guild id -> { rows = string[] }
---@param now integer
---@return table columns { key, units, price, time (put up), guild (its guild's id), n }
function MatchUtils.Listings(guilds, now)
    local columns = MatchUtils.NewColumns()
    columns.guild = {}
    guilds = guilds or {}
    local ids = {}
    for guildId in pairs(guilds) do
        ids[#ids + 1] = guildId
    end
    sort(ids, function(a, b) return tostring(a) < tostring(b) end)       -- (one order every reading: ties keep it)
    for _, guildId in ipairs(ids) do
        local record = guilds[guildId]
        if ListedUtils.Valid(record) then
            for _, row in ipairs(record.rows) do
                local key, stack, price, expiry = ListedUtils.ReadRow(row)
                if key and expiry >= now and stack > 0 then
                    if MatchUtils.Add(columns, key, stack, price, expiry - ListedUtils.DURATION_S) then
                        columns.guild[columns.n] = guildId
                    end
                end
            end
        end
    end
    return columns
end

-- The records' places in key order, then time order, then the order handed in.
local function Order(columns)
    local keys, times, list = columns.key, columns.time, {}
    for index = 1, columns.n do
        list[index] = index
    end
    sort(list, function(a, b)
        local keyA, keyB = keys[a], keys[b]
        if keyA ~= keyB then
            return keyA < keyB
        end
        local timeA, timeB = times[a], times[b]
        if timeA ~= timeB then
            return timeA < timeB
        end
        return a < b
    end)
    return list
end

---Match the sales to the purchases. A purchase is open to a sale of its key when bought at or before the sale's time
---(both are kept to the minute); a sale takes units oldest purchase first, as many as it sold and the purchases have
---left. A sale's cost is what it took at each purchase's price for one, its covered net the share of its net that its
---covered units are, its profit the covered net less the cost. A sale nothing covers has no cost, covered net or
---covered net or profit (nil): it is never a loss or a gain. Then his listings of a key, in the order put up, are each
---given first the units of the newest open purchase whose units not yet given are the listing's units exactly (a stack
---bought and listed whole; gsl-trades2, James 2026-12-08, the comment in the loop), and otherwise the units of its
---open purchases oldest first, each at most its units left not given yet, by the same rule the sales take units by: a
---listing is given only units of purchases bought at or before it was put up (gsl-tradesdbg, 2026-12-07; James: "The
---reconciliation of where they appear in the trade screen, showing as listed or flipped ... is definitely incorrect").
---Either way a listing is given the same number of units; only which purchase gives them differs. Sales keep oldest
---first alone: the exact preference for them would move flips' costs in the suite's worked cases (trades_match M7, M10).
---Through 0.46.0 a
---listing put up before a purchase was given its units, so a purchase still in the bag read Listed. One form of
---listings, with when each was put up: nothing gives a listing units of a purchase bought after it.
---Where `paired` is handed in, each sale and listing given units appends one entry to it: its purchases and the
---units of each, in turn (`{ p1, u1, p2, u2, ... }`), with `sale` or `listing` its index as handed in.
---A purchase is given what its resold units made (gsl-trades round 2, card B2, the plan's E10; the owner, 2026-12-07:
---"see our own past purchases, too, like whether or not we resold something"): the cost of the units sales took from
---it (`resoldCost`, at its price for one) and what they left (`resoldProfit`: the share of each such sale's net its
---units are, less that cost), each summed over the sales and rounded once; nil where no unit of it is resold. The
---sales' and the purchases' other figures are as before.
---@param purchases table NewColumns'
---@param sales table NewColumns'
---@param keep number the share of a price a sale leaves after fees
---@param listed table|nil his running listings (Listings'); nil: none
---Where `held` is handed in (gsl-trades2), it says how many units of an item he holds now, all his stores together
---(nil: not known): after the sales and the listings, the units of a key the journal has bought and neither sold nor
---listed, beyond what he holds, are written off his purchases oldest first (`gone`): they left his hands by a road the
---journal never sees (used, mailed, deconstructed, a sale it missed). A purchase whose units not sold are all written
---off reads Gone (Resold where some were sold). A listing's units are never written off; a listing given units oldest
---first can still be given a unit that is gone, while the unit it stands for is written off in its place.
---James, 2026-12-08 about 16:45: "I'm not sure that I have any more Wolf Totem shards ... What I do know is that an
---issue like this shouldn't perpetuate. It shouldn't perpetuate into the future." Worked out at each reading; nothing
---saved changes. A sale still takes units oldest first: one made after a unit left can take that unit, the journal not
---knowing when it left, and the write-off then falls on the next oldest unit not sold.
---@param paired table|nil where handed in, the pairings appended to it (the item's account in the log)
---@param held (fun(key: string): integer|nil)|nil the units of an item he holds now; nil or a nil answer: not known
---@return table { left, listed, gone, state, resoldCost, resoldProfit: by purchase; covered, net, coveredNet, cost, profit: by sale }, each indexed as its input
function MatchUtils.Match(purchases, sales, keep, listed, paired, held)
    local pKey, pUnits, pPrice, pTime, pN = purchases.key, purchases.units, purchases.price, purchases.time, purchases.n
    local sKey, sUnits, sPrice, sTime, sN = sales.key, sales.units, sales.price, sales.time, sales.n
    local left, given, gone, state = {}, {}, {}, {}
    local covered, net, coveredNet, cost, profit = {}, {}, {}, {}, {}
    local spentOn, madeOn = {}, {}      -- by purchase: the cost of its units resold and their share of the sales' nets, unrounded
    for index = 1, pN do
        left[index] = pUnits[index] > 0 and pUnits[index] or 0
        given[index], gone[index] = 0, 0
    end
    for index = 1, sN do
        net[index] = DealsUtils.Net(sPrice[index], keep)
        covered[index] = 0
    end
    local pOrder, sOrder = Order(purchases), Order(sales)
    local p, s = 1, 1
    while s <= sN do
        local key = sKey[sOrder[s]]
        while p <= pN and pKey[pOrder[p]] < key do
            p = p + 1
        end
        -- head: the oldest open purchase of the key; open: the first not bought by the sale's time.
        local head, open = p, p
        while s <= sN and sKey[sOrder[s]] == key do
            local sale = sOrder[s]
            local time = sTime[sale]
            while open <= pN and pKey[pOrder[open]] == key and pTime[pOrder[open]] <= time do
                open = open + 1
            end
            local want, took, spent = sUnits[sale], 0, 0
            local pair = paired and {} or nil
            while want > 0 and head < open do
                local purchase = pOrder[head]
                local take = min(want, left[purchase])
                if take > 0 then
                    left[purchase] = left[purchase] - take
                    want, took = want - take, took + take
                    local part = pPrice[purchase] * take / pUnits[purchase]
                    spent = spent + part
                    spentOn[purchase] = (spentOn[purchase] or 0) + part
                    madeOn[purchase] = (madeOn[purchase] or 0) + net[sale] * take / sUnits[sale]
                    if pair then
                        pair[#pair + 1] = purchase
                        pair[#pair + 1] = take
                    end
                end
                if left[purchase] <= 0 then
                    head = head + 1
                end
            end
            if took > 0 then
                covered[sale] = took
                cost[sale] = Round(spent)
                coveredNet[sale] = took >= sUnits[sale] and net[sale] or Round(net[sale] * took / sUnits[sale])
                profit[sale] = coveredNet[sale] - cost[sale]
                if pair then
                    pair.sale = sale
                    paired[#paired + 1] = pair
                end
            end
            s = s + 1
        end
        p = open
    end
    if listed then
        -- His listings, by the sales' rule: each, in the order put up, given the units left of the purchases of its
        -- key bought at or before it was put up: a purchase of its units exactly first, else oldest first.
        local lKey, lUnits, lTime, lN = listed.key, listed.units, listed.time, listed.n
        local lOrder = Order(listed)
        p = 1
        local l = 1
        while l <= lN do
            local key = lKey[lOrder[l]]
            while p <= pN and pKey[pOrder[p]] < key do
                p = p + 1
            end
            local head, open = p, p
            while l <= lN and lKey[lOrder[l]] == key do
                local listing = lOrder[l]
                local time = lTime[listing]
                while open <= pN and pKey[pOrder[open]] == key and pTime[pOrder[open]] <= time do
                    open = open + 1
                end
                local want = lUnits[listing] > 0 and lUnits[listing] or 0
                local pair = paired and {} or nil
                -- First the newest purchase open to it whose units not yet given are the listing's units exactly
                -- (James, 2026-12-08 about 16:35: "the 10 Wolf totem shards, it says \"part listed,\" but I believe
                -- that the full amount it was of, 10, was purchased and relisted. I think it should say \"listed
                -- 10,\" not \"part listed 10.\""): a stack bought and listed whole is that stack. Only where none is
                -- does the listing take units oldest first below; a purchase given whole here is passed over there
                -- (its units given are its units left), so no unit is given twice.
                local at = open - 1
                while want > 0 and at >= head do
                    local purchase = pOrder[at]
                    if left[purchase] - gone[purchase] - given[purchase] == want then
                        given[purchase] = left[purchase] - gone[purchase]
                        if pair then
                            pair[#pair + 1] = purchase
                            pair[#pair + 1] = want
                        end
                        want = 0
                    end
                    at = at - 1
                end
                while want > 0 and head < open do
                    local purchase = pOrder[head]
                    local give = min(want, left[purchase] - gone[purchase] - given[purchase])
                    if give > 0 then
                        given[purchase], want = given[purchase] + give, want - give
                        if pair then
                            pair[#pair + 1] = purchase
                            pair[#pair + 1] = give
                        end
                    end
                    if given[purchase] + gone[purchase] >= left[purchase] then
                        head = head + 1
                    end
                end
                if pair and #pair > 0 then
                    pair.listing = listing
                    paired[#paired + 1] = pair
                end
                l = l + 1
            end
            p = open
        end
    end
    if held then
        -- The units not sold that no listing was given, beyond what he holds now, written off oldest first (above).
        -- After the listings (the review's R1): a stack listed whole keeps its listing whatever unit left his hands.
        local at = 1
        while at <= pN do
            local key, last, spare = pKey[pOrder[at]], at, 0
            while last <= pN and pKey[pOrder[last]] == key do
                spare, last = spare + left[pOrder[last]] - given[pOrder[last]], last + 1
            end
            local have = spare > 0 and held(key) or nil
            if type(have) == "number" then
                local surplus = spare - math.max(0, have)
                local index = at
                while surplus > 0 and index < last do
                    local purchase = pOrder[index]
                    local off = min(surplus, left[purchase] - given[purchase])
                    if off > 0 then
                        gone[purchase], surplus = off, surplus - off
                    end
                    index = index + 1
                end
            end
            at = last
        end
    end
    for purchase = 1, pN do
        local units, give = left[purchase] - gone[purchase], given[purchase]
        if left[purchase] <= 0 then
            state[purchase] = SOLD
        elseif units <= 0 then
            state[purchase] = left[purchase] < pUnits[purchase] and SOLD or GONE    -- (some resold, the rest gone: Resold)
        elseif give >= units then
            state[purchase] = LISTED
        elseif give > 0 then
            state[purchase] = PART
        else
            state[purchase] = UNLISTED
        end
    end
    local resoldCost, resoldProfit = {}, {}
    for purchase, part in pairs(spentOn) do
        resoldCost[purchase] = Round(part)
        resoldProfit[purchase] = Round(madeOn[purchase]) - resoldCost[purchase]
    end
    return { left = left, listed = given, gone = gone, state = state, resoldCost = resoldCost, resoldProfit = resoldProfit,
        covered = covered, net = net, coveredNet = coveredNet, cost = cost, profit = profit }
end

---What a listing about to be posted would be matched to, by the matching's own rule (Match: his sales, then his running
---listings, in the order put up, take the units of the newest purchase bought by then whose units not yet given are
---theirs exactly, else of the oldest purchase bought by then that has units left): the
---listing is put after his running ones, at `time`, and the units it is given and what they cost are read off its
---pairing. So the purchase that stands for an item about to be listed is the one the Trades tab will pair its sale
---with (gsl-ux2; James, 2026-12-08 about 02:20: "it could be useful to show the price that we bought it at (if
---applicable) so that you can display the flip profit as well if that's possible.").
---@param purchases table NewColumns' of the item's purchases
---@param sales table NewColumns' of its own sales
---@param listings table NewColumns' of his running listings of it (Listings'); the new one is added to it
---@param key string the item's key
---@param units integer the units about to be listed
---@param time integer now
---@param keep number the share of a price a sale leaves after fees (Match's; the sales' nets only)
---@param held (fun(key: string): integer|nil)|nil Match's: what he holds now, the units about to be listed among them
---@return integer took the units of the new listing a purchase covers; 0: none
---@return number spent what those units cost, unrounded
function MatchUtils.Next(purchases, sales, listings, key, units, time, keep, held)
    if not MatchUtils.Add(listings, key, units, 0, time) then
        return 0, 0
    end
    local paired = {}
    -- (The units about to be listed are still in his bags and already among the listings: counted once.)
    local heldNow = held and function(of)
        local count = held(of)
        return count and math.max(0, count - (of == key and units or 0)) or nil
    end or nil
    MatchUtils.Match(purchases, sales, keep, listings, paired, heldNow)
    for _, pair in ipairs(paired) do
        if pair.listing == listings.n then
            local took, spent = 0, 0
            for at = 1, #pair, 2 do
                local purchase, give = pair[at], pair[at + 1]
                took, spent = took + give, spent + purchases.price[purchase] * give / purchases.units[purchase]
            end
            return took, spent
        end
    end
    return 0, 0
end

---The kind of a record's row on the Trades tab (TableUtils.TRADE_KINDS): a purchase is "bought"; an own sale is a
---"flip" where the matching gives it a cost, else "sold".
---@param form string "bought" or "sold": the record's kind in the journal
---@param index integer its place in the columns Match was handed
---@param match table Match's
---@return string
function MatchUtils.Kind(form, index, match)
    if form == "bought" then
        return "bought"
    end
    return match.cost[index] and "flip" or "sold"
end

---The matching's figures of one record onto its row, which holds its `units` and `price`: the one writer of them for
---the Trades tab's rows (Views.TradesRead) and an item's account in the log (ExplainActions, gsl-tradesdbg), so the two
---cannot differ. An own sale's net, units covered, covered net, cost, profit and price for one (its net's); a
---purchase's price for one, units left, units listed, state, and the cost and profit of its units resold; either's
---percent (DealsUtils.Return) where it has a cost.
---@param row table
---@param form string "bought" or "sold"
---@param index integer
---@param match table Match's
---@return table row
function MatchUtils.Figures(row, form, index, match)
    if form == "sold" then
        row.net, row.covered, row.coveredNet, row.cost, row.profit = match.net[index], match.covered[index], match.coveredNet[index], match.cost[index], match.profit[index]
        row.each = row.units > 0 and row.net and row.net / row.units or nil     -- (the net for one: the Price cell's, E3)
    else
        row.each = row.units > 0 and row.price / row.units or nil
        row.left, row.listed, row.state = match.left[index], match.listed[index], match.state[index]
        row.gone = match.gone and match.gone[index] or 0        -- (units not sold that left his hands unseen: Match's `held`)
        -- (A purchase's cost and profit are those of its units resold, resoldCost and resoldProfit: the Profit cell's,
        -- card B2. Nil where none is resold.)
        row.cost, row.profit = match.resoldCost[index], match.resoldProfit[index]
    end
    row.percent = row.cost and DealsUtils.Return(row.profit, row.cost) or nil
    return row
end

---The totals over a period, each record counted by its own time (`since` to `upTo`, both kept; nil: open): the
---purchases, the gold spent on them, the cost of their units left and of the part of those listed; the own sales, their
---net, how many had cover, the cost of their covered units and the flip profit (the sum over covered units). The
---figures are the sums of the rows' own (each rounded once, as a row shows it), so the totals are the rows added up.
---@param purchases table NewColumns'
---@param sales table NewColumns'
---@param match table Match's over them
---@param since integer|nil
---@param upTo integer|nil
---@return table { bought, spent, leftCost, listedCost, sales, net, covered, cost, profit }
function MatchUtils.Totals(purchases, sales, match, since, upTo)
    local totals = { bought = 0, spent = 0, leftCost = 0, listedCost = 0, sales = 0, net = 0, covered = 0, cost = 0, profit = 0 }
    local units, price, time = purchases.units, purchases.price, purchases.time
    local left, given = match.left, match.listed
    for index = 1, purchases.n do
        local at = time[index]
        if (not since or at >= since) and (not upTo or at <= upTo) then
            totals.bought, totals.spent = totals.bought + 1, totals.spent + price[index]
            if units[index] > 0 then
                totals.leftCost = totals.leftCost + Round(price[index] * left[index] / units[index])
                totals.listedCost = totals.listedCost + Round(price[index] * given[index] / units[index])
            end
        end
    end
    local net, cost, profit = match.net, match.cost, match.profit
    for index = 1, sales.n do
        local at = sales.time[index]
        if (not since or at >= since) and (not upTo or at <= upTo) then
            totals.sales, totals.net = totals.sales + 1, totals.net + net[index]
            if cost[index] then
                totals.covered = totals.covered + 1
                totals.cost, totals.profit = totals.cost + cost[index], totals.profit + profit[index]
            end
        end
    end
    return totals
end

GSL.MatchUtils = MatchUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("MatchUtils")
end
