-- GuildSalesLedgerQueryUtils.lua: reading the ledger's blocks (pure).
--
-- Every reading is a walk over block text, one block at a time, so the caller can spread it
-- over frames. Two kinds: totals per item (sales, units, gold, lowest and highest price for
-- one, the newest sale), and the best few hundred single sales by some order. Neither builds a
-- table per sale it does not keep, nor a string per sale read (StoreUtils.EachSale).
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils

local QueryUtils = {}

local EachSale = StoreUtils.EachSale

-- ---------------------------------------------------------------- walking blocks

---@param guildIds integer[]
---@param sinceTime integer|nil blocks whose newest sale is older are skipped
---@return table cursor
function QueryUtils.NewCursor(guildIds, sinceTime)
    return { ids = guildIds, gi = 1, bi = 1, since = sinceTime or 0, read = 0 }
end

---@param cursor table
---@param recordOf fun(guildId: integer): GuildSalesLedgerGuild|nil
---@return integer|nil guildId nil once every block has been handed out
---@return string|nil block
---@return integer|nil blockIndex
function QueryUtils.NextBlock(cursor, recordOf)
    while true do
        local guildId = cursor.ids[cursor.gi]
        if not guildId then
            return nil, nil, nil
        end
        local record = recordOf(guildId)
        if not record or cursor.bi > #record.blocks then
            cursor.gi = cursor.gi + 1
            cursor.bi = 1
        else
            local k = cursor.bi
            cursor.bi = k + 1
            cursor.read = cursor.read + 1
            if (record.bn[k] or 0) >= cursor.since then
                return guildId, record.blocks[k], k
            end
        end
    end
end

-- ---------------------------------------------------------------- totals per item

---@return GuildSalesLedgerTotals
function QueryUtils.NewTotals()
    return { count = {}, units = {}, gold = {}, lo = {}, hi = {}, last = {}, lastUnit = {}, prev = {} }
end

---Count one sale. The newest sale is tracked whatever its age; the rest only from `since` on.
---@param totals GuildSalesLedgerTotals
---@param item integer
---@param quantity integer
---@param price integer
---@param time integer seconds since 1970
---@param since integer
---@return boolean counted the sale fell inside the stretch
function QueryUtils.AddSale(totals, item, quantity, price, time, since)
    if quantity <= 0 then
        return false
    end
    local unit = price / quantity
    -- The newest sale and the one before it, whatever their age: how long ago the second-newest
    -- was says how fast the item sells (DealsUtils.Tier: two sales inside a day, a week...).
    local newest = totals.last[item] or 0
    if time > newest then
        if newest > 0 then
            totals.prev[item] = newest
        end
        totals.last[item] = time
        totals.lastUnit[item] = unit
    elseif time > (totals.prev[item] or 0) then
        totals.prev[item] = time
    end
    if time < since then
        return false
    end
    totals.count[item] = (totals.count[item] or 0) + 1
    totals.units[item] = (totals.units[item] or 0) + quantity
    totals.gold[item] = (totals.gold[item] or 0) + price
    local lo, hi = totals.lo[item], totals.hi[item]
    if not lo or unit < lo then
        totals.lo[item] = unit
    end
    if not hi or unit > hi then
        totals.hi[item] = unit
    end
    return true
end

---@param totals GuildSalesLedgerTotals
---@param block string
---@param since integer seconds since 1970
---@param allowed table<integer, boolean>|nil only these items, where given
---@return integer counted sales inside the stretch
function QueryUtils.AddBlock(totals, block, since, allowed)
    local counted = 0
    EachSale(block, function(item, quantity, price, time)
        if not allowed or allowed[item] then
            if QueryUtils.AddSale(totals, item, quantity, price, time, since) then
                counted = counted + 1
            end
        end
    end)
    return counted
end

-- ---------------------------------------------------------------- the tooltip's wider stretches

---The stretches the tooltip's rows cover, in days: the Days counted, then 30 days, then
---everything kept, each only where it is longer than the one before and within what is kept.
---@param firstDays integer the Days counted setting
---@param keepDays integer the Keep setting
---@return integer[] rising: { 7, 30, 90 }, { 7, 30 }, { 7, 14 }, { 30 }
function QueryUtils.Windows(firstDays, keepDays)
    local days = { math.max(1, firstDays) }
    local month = math.min(30, keepDays)
    if month > days[#days] then
        days[#days + 1] = month
    end
    if keepDays > days[#days] then
        days[#days + 1] = keepDays
    end
    return days
end

---Units sold and gold paid per item over one wider stretch. Nearly every item of the ledger has
---a sale in it, so both lists are filled from 1 up: a list without holes costs 16 bytes an
---item, a list with holes 40.
---
---A stretch read again takes the lists it has: two new lists an item list long, every reading,
---is memory the console's collector is slow to hand back.
---@param window GuildSalesLedgerWide|nil the stretch as it was read before, emptied and used again
---@param days integer
---@param since integer seconds since 1970
---@param items integer items in the ledger
---@return GuildSalesLedgerWide
function QueryUtils.NewWide(window, days, since, items)
    window = window or { units = {}, gold = {} }
    local units, gold = window.units, window.gold
    for position = 1, items do
        units[position], gold[position] = 0, 0
    end
    -- What lies past the item list (it was renumbered shorter) goes, wherever it lies: a sale
    -- added between readings can leave a hole, which the length operator stops at.
    for position in pairs(units) do
        if position > items then
            units[position], gold[position] = nil, nil
        end
    end
    window.days, window.since = days, since
    return window
end

---Count one sale in every wider stretch it falls into.
---@param wide GuildSalesLedgerWide[]
---@param item integer
---@param quantity integer
---@param price integer
---@param time integer seconds since 1970
function QueryUtils.AddWide(wide, item, quantity, price, time)
    for index = 1, #wide do
        local window = wide[index]
        if time >= window.since then
            window.units[item] = (window.units[item] or 0) + quantity
            window.gold[item] = (window.gold[item] or 0) + price
        end
    end
end

---When the second-newest sale of an item was, over the places the ledger holds it under.
---@param totals GuildSalesLedgerTotals
---@param positions integer[]
---@return integer|nil seconds since 1970; nil where fewer than two sales are known
---@return integer|nil newest when the newest was
function QueryUtils.Pace(totals, positions)
    local first, second = 0, 0
    local function Take(time)
        if time and time > 0 then
            if time > first then
                first, second = time, first
            elseif time > second then
                second = time
            end
        end
    end
    for _, item in ipairs(positions) do
        Take(totals.last[item])
        Take(totals.prev[item])
    end
    return second > 0 and second or nil, first > 0 and first or nil
end

---A block read once for the tooltip: the totals of the first stretch and the wider stretches.
---@param totals GuildSalesLedgerTotals
---@param wide GuildSalesLedgerWide[]
---@param block string
---@param since integer where the first stretch begins
---@return integer counted sales inside the first stretch
function QueryUtils.AddStatsBlock(totals, wide, block, since)
    local counted = 0
    EachSale(block, function(item, quantity, price, time)
        if QueryUtils.AddSale(totals, item, quantity, price, time, since) then
            counted = counted + 1
        end
        if quantity > 0 then
            QueryUtils.AddWide(wide, item, quantity, price, time)
        end
    end)
    return counted
end

---One item's figures, added up over the places the ledger holds it at (one, or several where
---its id is held under more than one key).
---@param totals GuildSalesLedgerTotals over the first stretch
---@param wide GuildSalesLedgerWide[]|nil
---@param positions integer[]
---@return GuildSalesLedgerFigures|nil nil where none of them has a sale on record
function QueryUtils.Figures(totals, wide, positions)
    local figures = { count = 0, units = 0, gold = 0, lo = nil, hi = nil, last = nil, lastUnit = nil, wide = {} }
    for _, item in ipairs(positions) do
        figures.count = figures.count + (totals.count[item] or 0)
        figures.units = figures.units + (totals.units[item] or 0)
        figures.gold = figures.gold + (totals.gold[item] or 0)
        local lo, hi, last = totals.lo[item], totals.hi[item], totals.last[item]
        if lo and (not figures.lo or lo < figures.lo) then
            figures.lo = lo
        end
        if hi and (not figures.hi or hi > figures.hi) then
            figures.hi = hi
        end
        if last and (not figures.last or last > figures.last) then
            figures.last, figures.lastUnit = last, totals.lastUnit[item]
        end
    end
    if not figures.last then
        return nil
    end
    -- When the second-newest sale was: the item's pace (DealsUtils.Tier).
    figures.second = (QueryUtils.Pace(totals, positions))
    for index, window in ipairs(wide or {}) do
        local units, gold = 0, 0
        for _, item in ipairs(positions) do
            units = units + (window.units[item] or 0)
            gold = gold + (window.gold[item] or 0)
        end
        figures.wide[index] = { days = window.days, units = units, gold = gold }
    end
    return figures
end

---@param totals GuildSalesLedgerTotals
---@return integer[] positions of the items with a sale inside the stretch
---@return integer sales
---@return integer gold
function QueryUtils.ItemsSold(totals)
    local positions, sales, gold = {}, 0, 0
    for item, count in pairs(totals.count) do
        if count > 0 then
            positions[#positions + 1] = item
            sales = sales + count
            gold = gold + (totals.gold[item] or 0)
        end
    end
    return positions, sales, gold
end

---@param totals GuildSalesLedgerTotals
---@param item integer
---@return number average price for one (gold paid over items sold); 0 without a sale
function QueryUtils.Average(totals, item)
    local units = totals.units[item] or 0
    if units <= 0 then
        return 0
    end
    return (totals.gold[item] or 0) / units
end

---Orders for the item rows: what the number is, and a row's number.
QueryUtils.ITEM_SORTS = { "units", "sales", "gold", "average", "cheapest", "recent", "name" }

---@param mode string a member of ITEM_SORTS
---@param totals GuildSalesLedgerTotals
---@param item integer
---@return number the figure the mode orders by (highest first; "cheapest" lowest first)
function QueryUtils.ItemFigure(mode, totals, item)
    if mode == "sales" then
        return totals.count[item] or 0
    elseif mode == "gold" then
        return totals.gold[item] or 0
    elseif mode == "average" or mode == "cheapest" then
        return QueryUtils.Average(totals, item)
    elseif mode == "recent" then
        return totals.last[item] or 0
    end
    return totals.units[item] or 0
end

---Put item positions in a mode's order.
---@param positions integer[] changed in place
---@param totals GuildSalesLedgerTotals
---@param mode string
---@param nameOf fun(item: integer): string lower-case name, asked only for the "name" order and for ties
function QueryUtils.SortItems(positions, totals, mode, nameOf)
    if mode == "name" then
        local names = {}
        for _, item in ipairs(positions) do
            names[item] = nameOf(item)
        end
        table.sort(positions, function(a, b)
            if names[a] ~= names[b] then
                return names[a] < names[b]
            end
            return a < b
        end)
        return
    end
    local figures = {}
    for _, item in ipairs(positions) do
        figures[item] = QueryUtils.ItemFigure(mode, totals, item)
    end
    local lowestFirst = mode == "cheapest"
    table.sort(positions, function(a, b)
        if figures[a] ~= figures[b] then
            if lowestFirst then
                return figures[a] < figures[b]
            end
            return figures[a] > figures[b]
        end
        return a < b
    end)
end

-- ---------------------------------------------------------------- the best single sales

---Orders for the sale rows.
QueryUtils.SALE_SORTS = { "newest", "price", "unitHigh", "unitLow", "quantity" }

---@param mode string a member of SALE_SORTS
---@return fun(quantity: integer, price: integer, time: integer): number a sale's rank; higher comes first
function QueryUtils.SaleRank(mode)
    if mode == "price" then
        return function(_quantity, price) return price end
    elseif mode == "unitHigh" then
        return function(quantity, price) return price / quantity end
    elseif mode == "unitLow" then
        return function(quantity, price) return -(price / quantity) end
    elseif mode == "quantity" then
        return function(quantity) return quantity end
    end
    return function(_quantity, _price, time) return time end
end

---@param limit integer how many sales to keep
---@return table top { rows, limit, floor, total, units, gold }
function QueryUtils.NewTop(limit)
    return { rows = {}, limit = limit, floor = nil, total = 0, units = 0, gold = 0 }
end

local function HigherRank(a, b)
    if a[7] ~= b[7] then
        return a[7] > b[7]
    end
    if a[4] ~= b[4] then
        return a[4] > b[4]
    end
    return a[1] < b[1]
end

---Sort what is held and cut it back to the limit.
---@param top table
---@return GuildSalesLedgerSale[] rows best first
function QueryUtils.SettleTop(top)
    local rows = top.rows
    table.sort(rows, HigherRank)
    for i = #rows, top.limit + 1, -1 do
        rows[i] = nil
    end
    if #rows >= top.limit then
        top.floor = rows[#rows][7]
    end
    return rows
end

---Read a block's sales into the top list; every matching sale is counted, only the best are kept.
---@param top table
---@param block string
---@param guildId integer
---@param since integer seconds since 1970
---@param rankOf fun(quantity: integer, price: integer, time: integer): number
---@param wantedItem integer|nil only this item, where given
---@param allowed table<integer, boolean>|nil only these items, where given
function QueryUtils.AddSalesBlock(top, block, guildId, since, rankOf, wantedItem, allowed)
    local rows = top.rows
    EachSale(block, function(item, quantity, price, time, flag)
        if time >= since and quantity > 0 and (not wantedItem or item == wantedItem) and (not allowed or allowed[item]) then
            top.total = top.total + 1
            top.units = top.units + quantity
            top.gold = top.gold + price
            local rank = rankOf(quantity, price, time)
            if not (top.floor and rank <= top.floor) then
                rows[#rows + 1] = { item, quantity, price, time, flag, guildId, rank }
                if #rows >= 2 * top.limit then
                    QueryUtils.SettleTop(top)
                end
            end
        end
    end)
end

-- ---------------------------------------------------------------- names

---A word with a minus before it ("-wrath") shuts out the names that hold it; the others have to
---be in the name. The words are kept as typed, minus and all: NameMatches and WordPatterns read it.
---@param word string
---@return string|nil what a name must not hold; nil where the word is one a name has to hold
local function Barred(word)
    if #word > 1 and string.sub(word, 1, 1) == "-" then
        return string.sub(word, 2)
    end
    return nil
end

---@param text string|nil what the player typed
---@return string[]|nil words lower case; nil where there is nothing to search for
function QueryUtils.SearchWords(text)
    local words = {}
    for word in string.gmatch(string.lower(text or ""), "%S+") do
        words[#words + 1] = word
    end
    if #words == 0 then
        return nil
    end
    return words
end

---@param lowerName string
---@param words string[]
---@return boolean every word is somewhere in the name, and none of the words with a minus before them
function QueryUtils.NameMatches(lowerName, words)
    for _, word in ipairs(words) do
        local barred = Barred(word)
        if barred then
            if string.find(lowerName, barred, 1, true) then
                return false
            end
        elseif not string.find(lowerName, word, 1, true) then
            return false
        end
    end
    return true
end

---A pattern per word that finds it in whatever case, so a name is searched as it stands: a
---lower-case copy of every name of an item list is a megabyte of strings a search.
---@param words string[] lower case
---@return string[] patterns with `barred[index]` true for a word a name must not hold
function QueryUtils.WordPatterns(words)
    local patterns = { barred = {} }
    for index, word in ipairs(words) do
        local barred = Barred(word)
        patterns.barred[index] = barred ~= nil
        patterns[index] = (string.gsub(barred or word, ".", function(character)
            if string.find(character, "%a") then
                return "[" .. string.lower(character) .. string.upper(character) .. "]"
            elseif string.find(character, "%p") then
                return "%" .. character
            end
            return character
        end))
    end
    return patterns
end

---@param text string an entry of an item list, "key;quality;name"
---@param patterns string[] QueryUtils.WordPatterns'
---@return boolean every word is somewhere in the name
function QueryUtils.ItemMatches(text, patterns)
    local first = string.find(text, ";", 1, true)
    local second = first and string.find(text, ";", first + 1, true)
    if not second then
        return false
    end
    local barred = patterns.barred
    for index, pattern in ipairs(patterns) do
        local found = string.find(text, pattern, second + 1) ~= nil
        if found == (barred ~= nil and barred[index] == true) then
            return false
        end
    end
    return true
end

---@param items string[] the item list
---@param words string[] lower case
---@return table<integer, boolean> allowed positions of the items whose name holds every word
---@return integer matches
function QueryUtils.MatchingItems(items, words)
    local allowed, matches = {}, 0
    local patterns = QueryUtils.WordPatterns(words)
    for position, text in ipairs(items) do
        if QueryUtils.ItemMatches(text, patterns) then
            allowed[position] = true
            matches = matches + 1
        end
    end
    return allowed, matches
end

-- ---------------------------------------------------------------- figures as text

---@param n number
---@return string the whole number with thousands separators
function QueryUtils.Number(n)
    local s = string.format("%.0f", math.floor((tonumber(n) or 0) + 0.5))
    local sign, digits = string.match(s, "^(%-?)(%d+)$")
    if not digits then
        return s
    end
    local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
    if string.sub(out, 1, 1) == "," then
        out = string.sub(out, 2)
    end
    return sign .. out
end

---@param n number a price for one
---@return string whole above 100, else with one decimal where it has one
function QueryUtils.Each(n)
    n = tonumber(n) or 0
    if n >= 100 or n == math.floor(n) then
        return QueryUtils.Number(n)
    end
    return string.format("%.1f", n)
end

---@param n number
---@return string a short form for a row: 950, 12.4k, 1.3M
function QueryUtils.Short(n)
    n = tonumber(n) or 0
    if n >= 1000000 then
        return string.format("%.1fM", n / 1000000)
    elseif n >= 10000 then
        return string.format("%.0fk", n / 1000)
    elseif n >= 1000 then
        return string.format("%.1fk", n / 1000)
    elseif n == math.floor(n) then
        return string.format("%d", n)
    end
    return string.format("%.1f", n)
end

---@param seconds number
---@return string how long ago: "just now", "5 min ago", "3 h ago", "2 d ago"
function QueryUtils.Ago(seconds)
    seconds = math.max(0, tonumber(seconds) or 0)
    if seconds < 60 then
        return "just now"
    elseif seconds < 3600 then
        return string.format("%d min ago", math.floor(seconds / 60))
    elseif seconds < 2 * 86400 then
        return string.format("%d h ago", math.floor(seconds / 3600))
    end
    return string.format("%d d ago", math.floor(seconds / 86400))
end

GSL.QueryUtils = QueryUtils
