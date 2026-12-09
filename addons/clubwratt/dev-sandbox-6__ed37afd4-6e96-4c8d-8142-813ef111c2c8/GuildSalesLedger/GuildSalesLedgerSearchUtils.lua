-- GuildSalesLedgerSearchUtils.lua: what a search at a trader says of the scan kept of that trader (pure).
--
-- A search is a part of the store: the listings that pass its filters, a page of a hundred at a
-- time, in the order asked for. Read against the scan kept of the trader it says three things:
--   stayed  a listing of the scan is among the results
--   new     a result the scan does not hold
--   gone    a listing of the scan that should be among the results and is not: it was bought or
--           taken down since the scan (the user, 2026-12-05: "determining if things should have
--           been there and are not there, so they either sold or were cancelled")
-- "Should be among the results" is two questions. Does the listing pass the filters: asked of the
-- game's own tables (SearchActions), with the price range answered here. And do the pages read
-- reach it: every page was read, or the results are in order of price and the listing lies before
-- the last one read.
--
-- A listing is never called gone on a guess: where a filter cannot be judged (SearchActions says
-- which), or the pages read do not reach, nothing is.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils

local SearchUtils = {}

-- A listing this near its end may have run out since the page was read: not called gone
-- (GoneUtils.TOLERANCE_S, the same hour).
SearchUtils.LEFT_SLACK_S = 3600

-- The game's own numbers for a filter's kind (ZO_TRADING_HOUSE_FEATURE_TYPE_*, tradinghousefeatures_shared.lua).
local FEATURE_DROPDOWN, FEATURE_LEVELRANGE = 1, 2
-- The first choice of a dropdown and the first subcategory of a category are "all of them".
local ANY = 1

---A search as its filters, read off the table the game keeps of it.
---@param searchTable table TRADING_HOUSE_SEARCH:CreateSearchTable(): "NameSearch", "SearchCategory", "SearchSubcategory", "PriceRange", "Quality" and the category's own filters by their keys
---@param featureTypes table<string, integer>|nil ZO_TRADING_HOUSE_FEATURE_TYPES: what kind of filter a key is
---@param categoryFeatures string[]|nil the keys of the filters the search's category has
---@param allItems boolean the search's category is the one that holds every item
---@return table spec { name, category, sub, priceMin, priceMax, choices = { key -> choice }, levels }
function SearchUtils.Spec(searchTable, featureTypes, categoryFeatures, allItems)
    local spec = { choices = {} }
    if type(searchTable) ~= "table" then
        return spec
    end
    if type(searchTable.NameSearch) == "string" and searchTable.NameSearch ~= "" then
        spec.name = searchTable.NameSearch
    end
    if not allItems and type(searchTable.SearchCategory) == "string" then
        spec.category = searchTable.SearchCategory
        spec.sub = type(searchTable.SearchSubcategory) == "string" and searchTable.SearchSubcategory or nil
    end
    if type(searchTable.PriceRange) == "table" then
        spec.priceMin, spec.priceMax = tonumber(searchTable.PriceRange[1]), tonumber(searchTable.PriceRange[2])
    end
    if type(searchTable.Quality) == "number" and searchTable.Quality ~= ANY then
        spec.choices.Quality = searchTable.Quality
    end
    if spec.category then
        for _, key in ipairs(categoryFeatures or {}) do
            local kind, saved = featureTypes and featureTypes[key], searchTable[key]
            if kind == FEATURE_DROPDOWN then
                if type(saved) == "number" and saved ~= ANY then
                    spec.choices[key] = saved
                end
            elseif kind == FEATURE_LEVELRANGE then
                if type(saved) == "table" and (saved[1] ~= nil or saved[2] ~= nil) then
                    spec.levels = true
                end
            elseif saved ~= nil then
                spec.unknown = key      -- a filter of a kind not known here: its search cannot be judged
            end
        end
    end
    return spec
end

---@param spec table
---@return boolean the search has a filter set: its results are a part of the store, not the store
function SearchUtils.IsFiltered(spec)
    return spec.name ~= nil or spec.category ~= nil or spec.priceMin ~= nil or spec.priceMax ~= nil or next(spec.choices) ~= nil or spec.levels == true
end

---@param spec table
---@return string the filters in a line, for a log and an alert ("everything" where none is set)
function SearchUtils.Describe(spec)
    local parts = {}
    if spec.name then
        parts[#parts + 1] = string.format("name %s", spec.name)
    end
    if spec.category then
        parts[#parts + 1] = string.format("category %s%s", spec.category, spec.sub and spec.sub ~= "AllSubcategories" and ("/" .. spec.sub) or "")
    end
    if spec.priceMin or spec.priceMax then
        parts[#parts + 1] = string.format("price %s to %s", spec.priceMin and tostring(spec.priceMin) or "any", spec.priceMax and tostring(spec.priceMax) or "any")
    end
    local keys = {}
    for key in pairs(spec.choices) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    for _, key in ipairs(keys) do
        parts[#parts + 1] = string.format("%s %d", key, spec.choices[key])
    end
    if spec.levels then
        parts[#parts + 1] = "a level range"
    end
    return #parts > 0 and table.concat(parts, ", ") or "everything"
end

---A name as two tellings of it compare: lower case, the grammar mark the game hangs on a name
---("^n") and the spaces around it gone.
---@param name string
---@return string
function SearchUtils.NormalName(name)
    local text = string.lower(tostring(name or ""))
    text = string.gsub(text, "%^.*$", "")
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")
    return text
end

---@param text string a search text
---@return string[] its words, lower case (letters, digits and whatever is neither ASCII punctuation nor space)
function SearchUtils.Words(text)
    local words = {}
    for word in string.gmatch(string.lower(tostring(text or "")), "[%w\128-\255]+") do
        words[#words + 1] = word
    end
    return words
end

---Whether a name can be one a search text stands for: it holds every word of the text. Wider
---than the game's own matching on purpose: it only saves asking the game about the names that
---cannot be.
---@param lowerName string a name in lower case
---@param words string[] SearchUtils.Words
---@return boolean
function SearchUtils.NameMayMatch(lowerName, words)
    for index = 1, #words do
        if not string.find(lowerName, words[index], 1, true) then
            return false
        end
    end
    return true
end

---@param spec table
---@param stack integer
---@param price integer gold for the stack
---@return boolean the listing is inside the search's price range, whichever of the stack's price
---and the price for one the trader goes by (the game does not say: a listing between the two readings is not judged)
function SearchUtils.InPrice(spec, stack, price)
    local low, high = spec.priceMin, spec.priceMax
    if not low and not high then
        return true
    end
    local forOne = price / math.max(1, stack)
    if low and (price < low or forOne < low) then
        return false
    end
    if high and (price > high or forOne > high) then
        return false
    end
    return true
end

---How near two values of an order are to count as the same place in it. A price for one is a
---division the trader may round its own way: within a gold of each other, two are not told apart.
---@param sortKind string "unit" or "total"
---@param value number
---@return number
function SearchUtils.Slack(sortKind, value)
    return (sortKind == "unit" and 1 or 0.005) + math.abs(value) * 1e-6
end

---What the pages read of a search reach.
---@param pages table<integer, table> by page number, the first 0: { rows = { { stack, price }... }, more = boolean (a page follows) }
---@param sortKind string|nil "unit" (the results are in order of the price for one), "total" (of the stack's price); nil: another order
---@param sortUp boolean the lowest first
---@return table|nil cover { whole = true }: every result was read; { kind, up, edge }: every result before `edge` was; nil: nothing can be said to be missing
---@return string|nil why where there is no cover
function SearchUtils.Coverage(pages, sortKind, sortUp)
    if not pages[0] then
        return nil, "its first page was not read (or was read too long before the others)"
    end
    local last = 0
    while pages[last + 1] do
        last = last + 1
    end
    if pages[last].more == false then
        return { whole = true, pages = last + 1 }
    end
    if sortKind ~= "unit" and sortKind ~= "total" then
        return nil, "further pages follow, and the results are not in order of price"
    end
    -- The last value read: whatever lies strictly before it is on a page read. That holds only
    -- if the rows do come in the order they are said to: every row read is checked against the
    -- one before it, and one out of place means the order is not what it is taken for (then
    -- "before the edge" would call a store's worth of listings gone).
    local edge = nil
    for number = 0, last do
        for _, row in ipairs(pages[number].rows) do
            local value = sortKind == "unit" and row.price / math.max(1, row.stack) or row.price
            if edge then
                local slack = SearchUtils.Slack(sortKind, edge)
                if (sortUp and value < edge - slack) or (not sortUp and value > edge + slack) then
                    return nil, "the rows do not come in the order of price they are said to be in"
                end
            end
            edge = value
        end
    end
    if not edge then
        return nil, "the last page read is empty"
    end
    return { kind = sortKind, up = sortUp == true, edge = edge, pages = last + 1 }
end

---@param cover table SearchUtils.Coverage's
---@param stack integer
---@param price integer
---@return boolean a listing of that stack and price would be on a page read
function SearchUtils.Covers(cover, stack, price)
    if cover.whole then
        return true
    end
    local value = cover.kind == "unit" and price / math.max(1, stack) or price
    -- Strictly before the edge: listings at the edge's own value may lie on the next page.
    local slack = SearchUtils.Slack(cover.kind, cover.edge)
    if cover.up then
        return value < cover.edge - slack
    end
    return value > cover.edge + slack
end

---@param cover table|nil
---@param why string|nil SearchUtils.Coverage's, where there is no cover
---@return string
function SearchUtils.CoverText(cover, why)
    if not cover then
        return "the pages read do not say what is missing" .. (why and (": " .. why) or "")
    end
    if cover.whole then
        return string.format("every result read (%d page(s))", cover.pages)
    end
    return string.format("%d page(s) read: results %s %s %s", cover.pages, cover.up and "under" or "over", string.format("%.0f", cover.edge),
        cover.kind == "unit" and "for one" or "for the stack")
end

---Read a scan's listings against a search's results.
---@param blocks string[] the scan's listings, "item,stack,price,expiry[,seller];"
---@param rowsByItem table<integer, table[]> the results by the item's place in the scan's item list: { stack, price, seller (its place in the scan's seller list; 0: none), used }; `used` and `known` are set on the rows a listing answers
---@param cover table|nil what the pages read reach; nil: nothing is called gone
---@param spec table the search's filters (its price range is judged here)
---@param now integer seconds since 1970
---@param passes (fun(item: integer): boolean)|nil whether an item of the scan passes the search's other filters; nil: nothing is called gone
---@param t0 integer|nil the scan's t0 where it is in the packed form (StoreUtils.EachSale)
---@param endSlack integer|nil where given, a row answers a listing only if their ends lie within this many seconds of each
---other (`row.expiry`): a scan's top-up (ScanActions), whose rows are a scan's own listings, each with its end, so a new
---stack of a seller's alike in all but its end to an older one is told apart from it (GoneUtils.TOLERANCE_S, the hour
---the comparison of two scans allows). nil: the end is not asked, as for a search
---@return table[] gone { item, stack, price, expiry, seller } of the listings that should be among the results and are not
---@return integer stayed listings of the scan that are among the results
function SearchUtils.Compare(blocks, rowsByItem, cover, spec, now, passes, t0, endSlack)
    local gone, stayed = {}, 0
    local judging = cover ~= nil and passes ~= nil
    local function Each(item, stack, price, expiry, seller)
        local rows = rowsByItem[item]
        if rows and endSlack then
            -- The row nearest its end, as the comparison of two scans takes it (GoneUtils.Compare; review N1: the first
            -- within the slack could take a listing alike but for its end).
            local best, bestApart = nil, nil
            for index = 1, #rows do
                local row = rows[index]
                if not row.used and row.stack == stack and row.price == price and row.seller == seller then
                    local apart = math.abs((row.expiry or 0) - expiry)
                    if apart <= endSlack and (not bestApart or apart < bestApart) then
                        best, bestApart = row, apart
                    end
                end
            end
            if best then
                best.used, best.known = true, true
                stayed = stayed + 1
                return
            end
        elseif rows then
            for index = 1, #rows do
                local row = rows[index]
                if not row.used and row.stack == stack and row.price == price and row.seller == seller then
                    row.used, row.known = true, true
                    stayed = stayed + 1
                    return
                end
            end
        end
        if judging and expiry - now > SearchUtils.LEFT_SLACK_S and SearchUtils.Covers(cover, stack, price) and SearchUtils.InPrice(spec, stack, price) and passes(item) then
            gone[#gone + 1] = { item = item, stack = stack, price = price, expiry = expiry, seller = seller }
        end
    end
    for index = 1, #blocks do
        StoreUtils.EachSale(blocks[index], Each, t0)
    end
    return gone, stayed
end

GSL.SearchUtils = SearchUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("SearchUtils")
end
