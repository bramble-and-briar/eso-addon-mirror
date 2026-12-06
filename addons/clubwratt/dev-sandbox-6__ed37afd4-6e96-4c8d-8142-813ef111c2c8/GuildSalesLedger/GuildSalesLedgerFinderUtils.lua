-- GuildSalesLedgerFinderUtils.lua: the trader scans as the ledger's screen lists them (pure).
--
-- Two lists over the scans kept (ScanUtils):
--   deals     the listings that would leave gold, bought and sold on at the average (DealsUtils'
--             margin, the one a trader's search results are marked by);
--   listings  every listing still for sale, cut to a name.
-- A row of either is a table:
--   trader    the guild whose store was scanned
--   item      the item's place in that scan's item list
--   key, quality, name   the item, as the scan keeps it
--   stack, price, expiry the listing; seller is the seller's place in the scan's seller list
--   margin, marginTsc, marginGuild, category   a deal's only
--
-- Finding the deals of a whole store asks the game about no item: a would-be deal is picked by
-- an estimate made from text alone (the scan's own item list, the ledger's totals, TSC Price
-- Fetcher's table), and only the best few hundred of those are then judged in full, each of
-- which costs the add-on memory a first look at an item takes. So the estimate may be too kind
-- and must not be too strict: a listing it leaves out is never judged.
--
-- The text is read off its bytes (StoreUtils.EachSale), so a reading of 60,000 listings leaves
-- no string behind: the add-on memory it is read in has a few megabytes to spare.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils
local QueryUtils = GSL.QueryUtils
local DealsUtils = GSL.DealsUtils

local FinderUtils = {}

-- Would-be deals judged in full by one reading, the best estimates first.
FinderUtils.MAX_CANDIDATES = 400
-- Would-be deals on fast sellers have a list of their own: their margins are the small ones, and
-- in one list the dear things would crowd them out.
FinderUtils.MAX_QUICK = 200

-- Gear is two categories (the user, 2026-12-05: "there should be craftable gear, bindable gear
-- ... as two separate filters"): "setgear" is a piece of a set the game keeps in its set
-- collections (it binds, and is reconstructed rather than bought to wear), "gear" every other
-- weapon, armour and jewelry: what is made at a station, and what drops of no set.
FinderUtils.CATEGORIES = { "all", "furnishing", "recipe", "motif", "gear", "setgear", "companion", "material", "consumable", "other" }
FinderUtils.GEAR = { gear = true, setgear = true }
FinderUtils.CATEGORY_LABELS = {
    all = "All",
    furnishing = "Furnishings",
    recipe = "Recipes & Plans",
    motif = "Motifs",
    gear = "Craftable Gear",
    setgear = "Bindable Gear",
    companion = "Companion Gear",
    material = "Craft Bag",
    consumable = "Consumables",
    other = "Other",
}
-- A tick beside the categories on the wide screen's Deals: only the deals on fast sellers (DealsUtils.Fast).
FinderUtils.FAST = "fast"
FinderUtils.FAST_LABEL = "Fast Sellers"
FinderUtils.DEAL_SORTS = { "margin", "return", "price" }
FinderUtils.DEAL_SORT_LABELS = { margin = "Most Gold", ["return"] = "Best Return", price = "Lowest Price" }
FinderUtils.LISTING_SORTS = { "unitLow", "priceLow", "quantity" }
FinderUtils.LISTING_SORT_LABELS = { unitLow = "Lowest Each", priceLow = "Lowest Price", quantity = "Largest Stack" }
-- The market list: one row per item over every scan, for the items whose listings average a
-- price for one inside a band. The scarce first: what few hold is what can be bought up.
FinderUtils.MARKET_SORTS = { "fewest", "most", "priceHigh", "priceLow" }
FinderUtils.MARKET_SORT_LABELS = { fewest = "Fewest Listed", most = "Most Listed", priceHigh = "Highest Price", priceLow = "Lowest Price" }
FinderUtils.BANDS = { "10k", "50k", "100k", "300k", "1m" }
FinderUtils.BAND_LABELS = { ["10k"] = "10k - 50k", ["50k"] = "50k - 100k", ["100k"] = "100k - 300k", ["300k"] = "300k - 1M", ["1m"] = "1M and up" }
FinderUtils.BAND_RANGES = { ["10k"] = { 10000, 50000 }, ["50k"] = { 50000, 100000 }, ["100k"] = { 100000, 300000 }, ["300k"] = { 300000, 1000000 }, ["1m"] = { 1000000, nil } }
-- Items one reading of the market holds: each is a row with a small table per trader, about a
-- kilobyte, held while the screen is open. A band that holds more is cut where the reading is
-- full, which the list says.
FinderUtils.MAX_MARKET_ITEMS = 600
FinderUtils.MAX_TRADER_LINES = 8

FinderUtils.NO_SCANS_TEXT = "No trader scan is kept. At a guild trader, or in a guild store of your own at a banker, search with nothing set and press Scan Trader: "
    .. "the listings it reads are what this list shows."
FinderUtils.NO_LISTING_TEXT = "No listing matches."

local GOLD = "|cDBC14D"
local OFF = "|r"

local function Gold(text)
    return GOLD .. text .. OFF
end

local function Has(list, value)
    for _, candidate in ipairs(list) do
        if candidate == value then
            return true
        end
    end
    return false
end

-- ---------------------------------------------------------------- ticks of three states
--
-- A tick of the one table's filters is in, out or not set (the user, 2026-12-05: "instead of
-- checkboxes, they need to have three states: definitely include; unchecked means it doesn't
-- matter; a third state, which means to exclude"). A list of ticks stays a list of strings: one
-- ticked in is its name, one ticked out its name after NOT. What they cut:
--   kinds       an item is each kind or not, one apart from the other: every kind ticked in
--               must hold and none ticked out may ("if I have deals and fast sellers checked,
--               then it needs to meet both of those criteria")
--   prices, categories   an item has one price band and one category: it must be in one of
--               those ticked in, where any is, and in none of those ticked out
-- and the three groups together, as before: all of them must let an item through.
FinderUtils.NOT = "!"

---@param list string[]|nil ticks
---@param name string
---@return "in"|"out"|nil how the name is ticked
function FinderUtils.TickOf(list, name)
    for _, tick in ipairs(list or {}) do
        if tick == name then
            return "in"
        elseif tick == FinderUtils.NOT .. name then
            return "out"
        end
    end
    return nil
end

---@param name string
---@param state "in"|"out"|nil
---@return string|nil the tick as a list holds it
function FinderUtils.TickText(name, state)
    if state == "in" then
        return name
    elseif state == "out" then
        return FinderUtils.NOT .. name
    end
    return nil
end

---@param state "in"|"out"|nil
---@return "in"|"out"|nil the state a press on the box leads to: in, then out, then not set
function FinderUtils.NextTick(state)
    if state == nil then
        return "in"
    elseif state == "in" then
        return "out"
    end
    return nil
end

---@param list string[]|nil ticks
---@return string[] ins the names ticked in
---@return string[] outs the names ticked out
function FinderUtils.SplitTicks(list)
    local ins, outs = {}, {}
    local length = #FinderUtils.NOT
    for _, tick in ipairs(list or {}) do
        if string.sub(tick, 1, length) == FinderUtils.NOT then
            outs[#outs + 1] = string.sub(tick, length + 1)
        else
            ins[#ins + 1] = tick
        end
    end
    return ins, outs
end

---@param label string a box's name
---@param state "in"|"out"|nil
---@return string the box's text: its name, or "Not " and its name in red where it is ticked out
function FinderUtils.TickLabel(label, state)
    if state == "out" then
        return "|cFF6060Not " .. label .. "|r"
    end
    return label
end

---The ticks a list holds of the names allowed, in the names' order.
---@param list any what the options hold
---@param names string[]
---@return string[]
local function TicksOf(list, names)
    local ticks = {}
    for _, name in ipairs(names) do
        local text = FinderUtils.TickText(name, FinderUtils.TickOf(type(list) == "table" and list or nil, name))
        if text then
            ticks[#ticks + 1] = text
        end
    end
    return ticks
end

---Put what the screen's options hold for the scan views back to a default where it is unknown.
---@param options table changed in place
function FinderUtils.Normalize(options)
    -- The best return first unless the player picked another order: the gold a deal leaves has
    -- its floor in the Deal from setting, and above that floor the return is what the errand is worth.
    if not Has(FinderUtils.DEAL_SORTS, options.dealSort) then
        options.dealSort = "return"
    end
    if not Has(FinderUtils.MARKET_SORTS, options.marketSort) then
        options.marketSort = "fewest"
    end
    if not Has(FinderUtils.BANDS, options.band) then
        options.band = "100k"
    end
    -- The one table's ticks: the kinds of item (none: everything listed; at first the deals) and
    -- the price bands of what one goes for (none: every price).
    -- Each in, out or not set (ticks of three states, above).
    options.kinds = type(options.kinds) == "table" and TicksOf(options.kinds, FinderUtils.KINDS) or { "deal" }
    -- (The prices are no filter of the one table from 0.30.0: the user, 2026-12-06: "I think you
    -- should remove the price ranges from the filter". Ticks saved from before are let go, so
    -- none goes on cutting the rows out of sight.)
    options.prices = {}
    -- When it was last seen: one of the choices, or any time.
    local within = tonumber(options.seenWithin)
    options.seenWithin = nil
    for _, choice in ipairs(FinderUtils.SEEN_CHOICES) do
        if within == choice then
            options.seenWithin = choice
        end
    end
    -- The wide screen's market: the price bands ticked, in the bands' order (none: every price
    -- from the lowest band up). Before there were ticks there was the one band.
    local bands = {}
    if type(options.bands) == "table" then
        for _, band in ipairs(FinderUtils.BANDS) do
            if Has(options.bands, band) then
                bands[#bands + 1] = band
            end
        end
    else
        bands[1] = options.band
    end
    options.bands = bands
    if not Has(FinderUtils.LISTING_SORTS, options.listingSort) then
        options.listingSort = "unitLow"
    end
    if not Has(FinderUtils.CATEGORIES, options.category) then
        options.category = "all"
    end
    -- The wide screen's deals and market: the categories ticked (none: every one), Fast Sellers
    -- among them, and the words of the deals' search.
    local ticked = {}
    local length = #FinderUtils.NOT
    -- Through 0.26.0 Gear was one category: a tick it had then is both of its two now, once.
    if not options.gearSplit and type(options.categories) == "table" then
        local state = FinderUtils.TickOf(options.categories, "gear")
        if state and not FinderUtils.TickOf(options.categories, "setgear") then
            options.categories[#options.categories + 1] = FinderUtils.TickText("setgear", state)
        end
    end
    options.gearSplit = true
    for _, tick in ipairs(type(options.categories) == "table" and options.categories or {}) do
        local out = type(tick) == "string" and string.sub(tick, 1, length) == FinderUtils.NOT
        local category = out and string.sub(tick, length + 1) or tick
        if category ~= "all" and (category == FinderUtils.FAST or Has(FinderUtils.CATEGORIES, category)) and not FinderUtils.TickOf(ticked, category) then
            ticked[#ticked + 1] = tick
        end
    end
    options.categories = ticked
end

---The ticks as a cut: the categories ticked, and whether Fast Sellers is.
---@param categories string[] the ticks
---@param withFast boolean the view knows fast sellers (the deals do; the market's rows do not)
---@return table<string, boolean> ticked the categories ticked in; empty: every one
---@return boolean fast only fast sellers
---@return table<string, boolean> out the categories ticked out (the one table's)
function FinderUtils.Ticks(categories, withFast)
    local ticked, fast, out = {}, false, {}
    local ins, outs = FinderUtils.SplitTicks(categories)
    for _, category in ipairs(ins) do
        if category == FinderUtils.FAST then
            fast = withFast
        else
            ticked[category] = true
        end
    end
    for _, category in ipairs(outs) do
        out[category] = true
    end
    return ticked, fast, out
end

---@param categories string[] the ticks
---@param withFast boolean|nil the view knows fast sellers
---@return string "All Categories", the one's label, "3 Categories", with "Fast: " before it where Fast Sellers is ticked
function FinderUtils.CategoriesLabel(categories, withFast)
    local names, fast = {}, false
    local ins, outs = FinderUtils.SplitTicks(categories)
    for _, category in ipairs(ins) do
        if category == FinderUtils.FAST then
            fast = withFast == true
        else
            names[#names + 1] = category
        end
    end
    local label = "All Categories"
    if #names == 1 then
        label = FinderUtils.CATEGORY_LABELS[names[1]] or label
    elseif #names > 1 then
        label = string.format("%d Categories", #names)
    end
    -- Ticked out: "All Categories but Furnishings", "Gear, not 2".
    if #outs == 1 then
        label = label .. (#names == 0 and " but " or ", not ") .. (FinderUtils.CATEGORY_LABELS[outs[1]] or outs[1])
    elseif #outs > 1 then
        label = label .. string.format(#names == 0 and " but %d" or ", not %d", #outs)
    end
    if fast then
        return #names == 0 and "Fast Sellers" or ("Fast: " .. label)
    end
    return label
end

-- ---------------------------------------------------------------- estimates from text

---@param text string comma-separated fields
---@param index integer
---@return number|nil the number the field in that place begins with, read off its bytes (no string is made) and rounded up to a whole one; nil where it begins with none
local function NumberField(text, index)
    local start = 1
    for _ = 1, index - 1 do
        local comma = string.find(text, ",", start, true)
        if not comma then
            return nil
        end
        start = comma + 1
    end
    local value, digits = 0, 0
    for position = start, #text do
        local code = string.byte(text, position)
        if code < 48 or code > 57 then
            if code == 46 and digits > 0 then
                -- a decimal point: the estimate is rounded up, never under the price itself
                value = value + 1
            end
            break
        end
        value, digits = value * 10 + (code - 48), digits + 1
    end
    if digits == 0 then
        return nil
    end
    return value
end

---The highest average TSC Price Fetcher's table has for an item in a quality. Its entry is 18
---fields: average, lowest and highest for each of five qualities, then for the item whatever
---its quality ("-" where it has none). TSC's own price is the quality's, else the item's; a set
---piece is priced by the item's (TooltipActions). The estimate takes the higher of the two, so
---for an item the table has, it is never under the price the full judging will use. (An item
---with no entry and no guild average found from text has no estimate and is never judged: a set
---piece the ledger holds under another name than the scan's is the known case. And gear that is
---no set piece, sold under a key of the piece form and listed under another, is estimated as the
---piece of its name would be, against the lower of both averages, where the judging has TSC's
---alone: taking TSC's alone for every piece found by name would crowd the best few hundred
---with set gear TSC rates above what the guilds sell it for.)
---@param entry any what TSC's table holds under the item's id
---@param quality integer the item's quality as the scan keeps it
---@return number|nil nil where this is no entry, or one in another form
function FinderUtils.TscEstimate(entry, quality)
    if type(entry) ~= "string" then
        return nil
    end
    local index = math.max(1, math.min(5, (tonumber(quality) or 0) + 1))
    local exact = NumberField(entry, (index - 1) * 3 + 1)
    local whole = NumberField(entry, 16)
    local best = nil
    if exact and exact > 0 then
        best = exact
    end
    if whole and whole > 0 and (not best or whole > best) then
        best = whole
    end
    return best
end

---TSC's average for an item in a quality and no other: the estimate for gear that goes for its
---own quality (Tooltip.TscPrice), once the judging has found the item to be such.
---@param entry any what TSC's table holds under the item's id
---@param quality integer the item's quality as the scan keeps it
---@return number|nil
function FinderUtils.TscExact(entry, quality)
    if type(entry) ~= "string" then
        return nil
    end
    local index = math.max(1, math.min(5, (tonumber(quality) or 0) + 1))
    local exact = NumberField(entry, (index - 1) * 3 + 1)
    return exact and exact > 0 and exact or nil
end

---The lowest of TSC's averages for an item id in a quality: that quality's and the item's over
---every quality. What a kind of a piece of gear adds to what the gear goes for (GearName).
---@param entry any what TSC's table holds under the item's id
---@param quality integer the item's quality as the scan keeps it
---@return number|nil
function FinderUtils.TscLowest(entry, quality)
    local exact, whole = FinderUtils.TscExact(entry, quality), FinderUtils.TscWhole(entry)
    if exact and whole then
        return math.min(exact, whole)
    end
    return exact or whole
end

---The name gear goes by in the Market, where an item's text may be gear's at all.
---
---The user, 2026-12-05: "unless it's companion gear, all items (regardless of quality, style,
---traits, or enchantments) should be considered the same ... it's either craftable (and I don't
---really care, honestly), or it's bound, which means that a person is going to reconstruct it.
---They're not going to typically use the one that was sold. I want you to group all different
---variations of the same item together."
---
---The game numbers each trait of a piece of gear as an item of its own, and a scan keeps each
---quality and level of one under a key of its own; what they share is the name. Text alone
---cannot say that an item is gear, only that it may be: its key has a level of 2 or more (a
---material, a plan, a furnishing and a companion's gear have 1) and no instance (a made potion's
---or poison's effects). A glyph passes too, and goes for its own quality: so of two items of
---one name the game is asked once what they are (FinderActions' GearVerdict).
---@param text string an item text, "id:subtype:level:instance;quality;name"
---@return string|nil name nil where the text cannot be gear's
function FinderUtils.GearName(text)
    local find, byte = string.find, string.byte
    local first = find(text, ":", 1, true)
    local second = first and find(text, ":", first + 1, true)
    local third = second and find(text, ":", second + 1, true)
    if not third then
        return nil
    end
    local digits = third - second - 1
    if digits < 1 or digits > 2 then
        return nil
    end
    local lead = byte(text, second + 1)
    if lead < 48 or lead > 57 or (digits == 1 and lead < 50) then
        return nil      -- no level, or level 0 or 1
    end
    if byte(text, third + 1) ~= 48 or byte(text, third + 2) ~= 59 then
        return nil      -- an instance other than 0
    end
    local last = find(text, ";", third + 3, true)
    if not last or last >= #text then
        return nil
    end
    return string.sub(text, last + 1)
end

-- Gear of one name and one level is one item (the user, 2026-12-05: "the level of gear should
-- definitely be a separate entry. Most all gear in the game is going to be max level, and if
-- it's craftable, it'll be sub-max level ... they're definitely different if the levels are
-- different"). A level is a rank: the level below 50, 1000 and the champion points from there
-- (1160 at the most). An item's text does not say it: its key's second and third fields (the
-- "level code") stand for it together with the quality, and the game is asked once a code
-- (FinderActions' RankOf). A gear's key in the index is its name and its rank.
FinderUtils.MAX_RANK = 1160
local RANK_SEP = " @"

---@param text string an item text
---@return string|nil code the key's second and third fields, "364:50"
function FinderUtils.LevelCode(text)
    local first = string.find(text, ":", 1, true)
    local second = first and string.find(text, ":", first + 1, true)
    local third = second and string.find(text, ":", second + 1, true)
    return third and string.sub(text, first + 1, third - 1) or nil
end

---@param level integer|nil the level an item asks for
---@param champion integer|nil the champion points it asks for
---@return integer rank
function FinderUtils.Rank(level, champion)
    champion = tonumber(champion) or 0
    if champion > 0 then
        return 1000 + champion
    end
    return math.max(0, tonumber(level) or 0)
end

---@param rank integer
---@return string "CP 150", "Level 20"; "" for the highest, which most gear has, and for one not known
function FinderUtils.RankLabel(rank)
    if rank >= FinderUtils.MAX_RANK or rank <= 0 then
        return ""
    elseif rank > 1000 then
        return "CP " .. (rank - 1000)
    end
    return "Level " .. rank
end

FinderUtils.ANY_RANK = 0    -- in a gear's key: every level of the name (FinderActions' GearKeyOf)

---@param name string FinderUtils.GearName's
---@param rank integer FinderUtils.ANY_RANK: of any level
---@return string key what gear of that name and level goes by in the index
function FinderUtils.GearKey(name, rank)
    return name .. RANK_SEP .. rank
end

---@param key string FinderUtils.GearKey's
---@return string|nil name, integer|nil rank
function FinderUtils.ReadGearKey(key)
    local name, rank = string.match(key, "^(.*)" .. RANK_SEP .. "(%d+)$")
    return name, tonumber(rank)
end

---Where gear of a name and a level is in a scan's item list, in every kind listed.
---@param items string[] the scan's item list
---@param key string FinderUtils.GearKey's
---@param rankOf fun(text: string): integer the rank of an item text (FinderActions' RankOf)
---@return table<integer, boolean> positions
function FinderUtils.ItemsOfGearName(items, key, rankOf)
    local set = {}
    local name, rank = FinderUtils.ReadGearKey(key)
    if not name then
        return set
    end
    local length = #name
    for position, text in ipairs(items) do
        local from = #text - length
        -- The name at the text's end first: no string is made for the rest.
        if from > 1 and string.byte(text, from) == 59 and string.sub(text, from + 1) == name and FinderUtils.GearName(text) == name and (rank == FinderUtils.ANY_RANK or rankOf(text) == rank) then
            set[position] = true
        end
    end
    return set
end

---What the Market says in place of its rows where add-on memory has no room for them.
---@param usedMb number the add-on pool
---@param offMb number where the game switches every add-on off
---@return string
function FinderUtils.NoRoomText(usedMb, offMb)
    return string.format("Add-on memory is at %d of the %d MB the game switches every add-on off at, so the Market is not read. Close the game and start it again (a UI reload gives little back), then open the Market first.",
        math.floor(usedMb + 0.5), offMb)
end

---@param entry any what TSC's table holds under the item's id
---@return number|nil TSC's average for the item whatever its quality ("Item Avg")
function FinderUtils.TscWhole(entry)
    if type(entry) ~= "string" then
        return nil
    end
    local whole = NumberField(entry, 16)
    return whole and whole > 0 and whole or nil
end

---The average a would-be deal is estimated against: the lower of the two there are.
---@param tsc number|nil
---@param guild number|nil
---@return number|false
function FinderUtils.Estimate(tsc, guild)
    if tsc and guild then
        return math.min(tsc, guild)
    end
    return tsc or guild or false
end

---Read a block of a scan's listings for would-be deals. Every one is counted; the best by the
---estimated margin are kept, in the form of a sale read back (QueryUtils' top list).
---@param top table QueryUtils.NewTop's
---@param block string
---@param traderId integer
---@param now integer a listing run out before it is none
---@param skipSeller integer the player's own place in the scan's seller list (0: none)
---@param estimateOf fun(item: integer): number|false, boolean|nil the average an item is estimated against, and whether it is a fast seller
---@param keepShare number
---@param threshold integer the margin a deal starts at
---@param quickTop table|nil a top list for the would-be deals on fast sellers that leave less than the threshold
---@param quick integer|nil the margin a deal on a fast seller starts at
---@return integer listings still for sale, the player's own left out
function FinderUtils.AddCandidates(top, block, traderId, now, skipSeller, estimateOf, keepShare, threshold, quickTop, quick)
    local listings = 0
    local function Add(list, item, stack, price, time, seller, margin)
        list.total = list.total + 1
        if not (list.floor and margin <= list.floor) then
            local rows = list.rows
            rows[#rows + 1] = { item, stack, price, time, seller, traderId, margin }
            if #rows >= 2 * list.limit then
                QueryUtils.SettleTop(list)
            end
        end
    end
    StoreUtils.EachSale(block, function(item, stack, price, time, seller)
        if time >= now and stack > 0 and price > 0 and not (skipSeller > 0 and seller == skipSeller) then
            listings = listings + 1
            local estimate, fast = estimateOf(item)
            if estimate then
                local margin = DealsUtils.Margin(price, stack, estimate, keepShare)
                if margin >= threshold then
                    Add(top, item, stack, price, time, seller, margin)
                elseif fast and quickTop and margin >= quick then
                    Add(quickTop, item, stack, price, time, seller, margin)
                end
            end
        end
    end)
    return listings
end

---What a scan's end says of the deals its store holds.
---@param name string the trader
---@param rows table[] the deals at that trader: { name, stack, margin, price, fast }
---@return string|nil nil where there is none
function FinderUtils.ScanDealsText(name, rows)
    if #rows == 0 then
        return nil
    end
    local sorted, fast = {}, 0
    for index, row in ipairs(rows) do
        sorted[index] = row
        if row.fast then
            fast = fast + 1
        end
    end
    -- The best first: an alert is cut short on the screen, and what is cut should be the least
    -- of them (the user, 2026-12-05: "make sure they're in order so that the best deal is shown
    -- first, because it is cut off up there"). The best is what sells fastest, and among those
    -- the highest return (DealsUtils.Rank: "the deals that are most valuable are the ones that
    -- are just easy flips").
    table.sort(sorted, function(a, b)
        local rankA, rankB = DealsUtils.Rank(a.tier or 0, a.margin, a.price), DealsUtils.Rank(b.tier or 0, b.margin, b.price)
        if rankA ~= rankB then
            return rankA > rankB
        end
        if a.margin ~= b.margin then
            return a.margin > b.margin
        end
        return a.name < b.name
    end)
    local named = {}
    for index = 1, math.min(3, #sorted) do
        local row = sorted[index]
        named[index] = string.format("%s%s %s (%d%%)%s%s", row.name, row.stack > 1 and (" x" .. QueryUtils.Number(row.stack)) or "", DealsUtils.Signed(row.margin),
            DealsUtils.Return(row.margin, row.price) or 0, (row.tier or 0) > 0 and (", " .. DealsUtils.TIER_SAYS[row.tier]) or "", row.fast and ", fast" or "")
    end
    return string.format("%s: %d deal(s)%s. %s%s", name, #rows, fast > 0 and string.format(", %d on fast sellers", fast) or "", table.concat(named, "; "),
        #sorted > 3 and string.format("; and %d more, in Market", #sorted - 3) or "")
end

-- ---------------------------------------------------------------- orders

---@param mode string a member of LISTING_SORTS
---@return fun(quantity: integer, price: integer, time: integer): number a listing's rank; higher comes first
function FinderUtils.ListingRank(mode)
    if mode == "priceLow" then
        return function(_quantity, price) return -price end
    elseif mode == "quantity" then
        return function(quantity) return quantity end
    end
    return function(quantity, price) return -(price / quantity) end
end

---@param mode string a member of DEAL_SORTS
---@param row table a deal
---@return number the figure the mode orders by; higher comes first
function FinderUtils.DealFigure(mode, row)
    if mode == "return" then
        return row.margin / math.max(1, row.price)
    elseif mode == "price" then
        return -row.price
    end
    return row.margin
end

---The deals a list shows: cut to a category, a trader and a name, in an order.
---@param rows table[] every deal a reading found
---@param category string a member of CATEGORIES
---@param traderId integer|nil one trader, or nil for all
---@param words string[]|nil the search in effect
---@param mode string a member of DEAL_SORTS
---@param limit integer rows to show
---@return table[] shown best first
---@return integer matched
function FinderUtils.ShowDeals(rows, category, traderId, words, mode, limit)
    local matched = {}
    for _, row in ipairs(rows) do
        if (category == "all" or row.category == category) and (not traderId or row.trader == traderId)
            and (not words or QueryUtils.NameMatches(string.lower(row.name), words)) then
            matched[#matched + 1] = row
        end
    end
    local figures = {}
    for _, row in ipairs(matched) do
        figures[row] = FinderUtils.DealFigure(mode, row)
    end
    table.sort(matched, function(a, b)
        if figures[a] ~= figures[b] then
            return figures[a] > figures[b]
        end
        if a.margin ~= b.margin then
            return a.margin > b.margin
        end
        if a.price ~= b.price then
            return a.price < b.price
        end
        if a.trader ~= b.trader then
            return a.trader < b.trader
        end
        if a.item ~= b.item then
            return a.item < b.item
        end
        return a.expiry < b.expiry
    end)
    local shown = {}
    for index = 1, math.min(#matched, limit) do
        shown[index] = matched[index]
    end
    return shown, #matched
end

---@param list string[]
---@param counts table<string, integer>
---@param current string
---@return string the member after `current` that has rows, "all" always being one
function FinderUtils.NextCategory(list, counts, current)
    local at = 1
    for index, candidate in ipairs(list) do
        if candidate == current then
            at = index
            break
        end
    end
    for step = 1, #list do
        local candidate = list[(at + step - 1) % #list + 1]
        if candidate == "all" or (counts[candidate] or 0) > 0 then
            return candidate
        end
    end
    return "all"
end

---@param rows table[] deals
---@param traderId integer|nil
---@return table<string, integer> deals per category
function FinderUtils.CategoryCounts(rows, traderId)
    local counts = {}
    for _, row in ipairs(rows) do
        if not traderId or row.trader == traderId then
            counts[row.category] = (counts[row.category] or 0) + 1
        end
    end
    return counts
end

---@param expiry integer when a listing runs out
---@return integer when it was put up: a listing runs 30 days
function FinderUtils.ListedAt(expiry)
    return expiry - GSL.ListedUtils.DURATION_S
end

-- ---------------------------------------------------------------- a deal's competition

-- A listing is a deal against an average only while the item is not on offer for less all over:
-- with this many other listings of the item under the average, what it would sell at is the
-- cheapest of them, not the average. One or two can be bought as well, or are flukes; from here
-- on they are the going price.
FinderUtils.CROWD = 3

---@param average number the average for one the item's deals were judged by
---@return table what is counted of an item's listings over every scan
function FinderUtils.NewListed(average)
    return { average = average, count = 0, under = 0, lo = nil, loCount = 0, nextLo = nil, low = {}, band = {} }
end

---Count a block's listings of the items that have a deal: how many, how many under the average,
---and the two lowest prices for one.
---@param byText table<string, table> FinderUtils.NewListed's, by item text
---@param byPosition table<integer, table|false> this scan's items' counts, filled on the way (false: none)
---@param block string a scan's listings
---@param items string[] that scan's item list
---@param now integer
---@param skip integer|nil the player's place among that scan's sellers (0 or nil: none): own listings are no competition
function FinderUtils.AddListed(byText, byPosition, block, items, now, skip)
    skip = skip or 0
    StoreUtils.EachSale(block, function(item, stack, price, time, seller)
        if time >= now and stack > 0 and price > 0 and not (skip > 0 and seller == skip) then
            local listed = byPosition[item]
            if listed == nil then
                listed = byText[items[item] or ""] or false
                byPosition[item] = listed
            end
            if listed then
                FinderUtils.CountListed(listed, price / stack)
            end
        end
    end)
end

-- What an item's listings say it goes for, where that is less than its average. The user,
-- 2026-12-05: "it said it goes for 867 or 829, which is the TSC average, but there's tons of
-- listings for it at 700, so it wasn't that much of a deal", and "if there are no current prices
-- that are higher than the TSE average, pretty much just use the current listing price"; and
-- before that, of a deal at a fifth of its average: "it's listed at like six other places for
-- less of a deal".
--   Three or more listings under the average: the third cheapest of them is what it goes for.
--   One or two cheap listings are deals; three are the price.
--   But where that third is a bargain itself (under half the average) and three or more
--   listings stand between half the average and the average, the third cheapest of those is:
--   three at 300 among fifty at 700 leave the item going for 700, and are deals. With no such
--   crowd above them the bargains are the price: the average is stale.
--   Two listings in all, both between half the average and the average: the dearer of them.
--   No listing is above the average, so the average is not what is asked.
--   Otherwise the average stands. One listing alone under it is a deal, not a price.

---@param each number a listing's price for one
---@param average number
---@return boolean the listing is under the average and no bargain (no less than half of it)
function FinderUtils.Eligible(each, average)
    return each < average and each >= average * GSL.MarketUtils.BARGAIN_SHARE
end

---One more price into the CROWD lowest kept of a kind, rising.
---@param lowest number[]
---@param each number
function FinderUtils.KeepLowest(lowest, each)
    local size = #lowest
    if size < FinderUtils.CROWD or each < lowest[size] then
        local at = math.min(size + 1, FinderUtils.CROWD)
        while at > 1 and lowest[at - 1] > each do
            lowest[at] = lowest[at - 1]
            at = at - 1
        end
        lowest[at] = each
    end
end

---@param low number[] the item's lowest prices for one under the average, rising (CROWD of them at the most)
---@param band number[] the lowest of those that are no bargains (FinderUtils.Eligible), rising
---@param count integer its listings in all
---@param average number
---@return number|nil nil where the average stands
function FinderUtils.GoingOf(low, band, count, average)
    local crowd = FinderUtils.CROWD
    local third = low[crowd]
    if third then
        if third < average * GSL.MarketUtils.BARGAIN_SHARE and band[crowd] then
            return band[crowd]
        end
        return third
    end
    return count == 2 and band[2] or nil
end

---@param prices number[] the prices for one of every listing of the item (the player's own left out), rising
---@param average number
---@return number|nil nil where the average stands
function FinderUtils.Going(prices, average)
    local low, band = {}, {}
    for _, each in ipairs(prices) do
        if each < average then
            FinderUtils.KeepLowest(low, each)
            if FinderUtils.Eligible(each, average) then
                FinderUtils.KeepLowest(band, each)
            end
        end
    end
    return FinderUtils.GoingOf(low, band, #prices, average)
end

---One listing of an item taken into its counts (FinderUtils.NewListed's).
---@param listed table
---@param each number its price for one
function FinderUtils.CountListed(listed, each)
    listed.count = listed.count + 1
    if each < listed.average then
        listed.under = listed.under + 1
    end
    -- Its lowest under the average, and the lowest of those that are no bargains (FinderUtils.GoingOf).
    if each < listed.average then
        FinderUtils.KeepLowest(listed.low, each)
        if FinderUtils.Eligible(each, listed.average) then
            FinderUtils.KeepLowest(listed.band, each)
        end
    end
    if not listed.lo or each < listed.lo then
        listed.nextLo, listed.lo, listed.loCount = listed.lo, each, 1
    elseif each == listed.lo then
        listed.loCount = listed.loCount + 1
    elseif not listed.nextLo or each < listed.nextLo then
        listed.nextLo = each
    end
end

---A deal set against the other listings of its item.
---@param row table a deal: { price, stack, average, margin }; given `others`, `othersUnder`, `otherLow`, and judged anew where the item is crowded
---@param listed table|nil FinderUtils.AddListed's counts for the row's item
---@param keepShare number
---@return boolean crowded the deal is now judged by what the item's listings say it goes for
function FinderUtils.SetAgainstOthers(row, listed, keepShare)
    if not listed or listed.count < 1 then
        row.others, row.othersUnder, row.otherLow = 0, 0, nil
        return false
    end
    local each = row.price / row.stack
    row.others = listed.count - 1
    row.othersUnder = math.max(0, listed.under - (each < listed.average and 1 or 0))
    -- The cheapest of the others: the lowest price, unless this listing is the only one at it.
    if each > listed.lo or listed.loCount > 1 then
        row.otherLow = listed.lo
    else
        row.otherLow = listed.nextLo
    end
    -- What the listings say the item goes for, this one among them (FinderUtils.Going): until
    -- 0.27.0 the cheapest other listing, and only where CROWD others lay under the average.
    local going = FinderUtils.GoingOf(listed.low, listed.band, listed.count, row.average)
    if going then
        row.average, row.fromListed = going, true
        row.margin = DealsUtils.Margin(row.price, row.stack, going, keepShare)
        return true
    end
    return false
end

-- ---------------------------------------------------------------- the market

---@param each number a listing's price for one
---@param lo number
---@param hi number|nil
---@return boolean inside the band (its upper bound left out; none where nil)
local function InBand(each, lo, hi)
    return each >= lo and (hi == nil or each < hi)
end

---The first of a market reading's two passes over a block: an item with a listing whose price
---for one lies inside the band gets a row. Items are told apart by their text, which is the same
---string in every scan that lists the same link, so nothing is made but the rows.
---@param byText table<string, table> the rows so far, by item text
---@param rows table[] the same rows in the order found
---@param block string a scan's listings
---@param items string[] that scan's item list
---@param now integer a listing run out before it is none
---@param lo number
---@param hi number|nil
---@param limit integer rows a reading holds at most
---@return integer over listings inside the band whose item got no row because the reading is full
function FinderUtils.MarkMarket(byText, rows, block, items, now, lo, hi, limit)
    local over = 0
    StoreUtils.EachSale(block, function(item, stack, price, time)
        if time >= now and stack > 0 and price > 0 and InBand(price / stack, lo, hi) then
            local text = items[item]
            if text and not byText[text] then
                if #rows >= limit then
                    over = over + 1
                    return
                end
                local key, quality, name = StoreUtils.ReadItem(text)
                if key then
                    local row = { key = key, quality = quality, name = name, count = 0, units = 0, gold = 0, lo = nil, hi = nil, traders = 0, at = {}, soonest = nil }
                    byText[text] = row
                    rows[#rows + 1] = row
                end
            end
        end
    end)
    return over
end

---The second pass: every listing of an item that has a row is counted, inside the band or not,
---in all and for its trader.
---@param byText table<string, table>
---@param byPosition table<integer, table|false> this scan's items' rows, filled on the way (false: no row)
---@param block string
---@param items string[]
---@param traderId integer
---@param now integer
---@return integer counted
function FinderUtils.AddMarketBlock(byText, byPosition, block, items, traderId, now)
    local counted = 0
    StoreUtils.EachSale(block, function(item, stack, price, time)
        if time >= now and stack > 0 and price > 0 then
            local row = byPosition[item]
            if row == nil then
                row = byText[items[item] or ""] or false
                byPosition[item] = row
            end
            if row then
                local each = price / stack
                counted = counted + 1
                row.count, row.units, row.gold = row.count + 1, row.units + stack, row.gold + price
                -- The listing that runs out first is the one up the longest.
                if not row.soonest or time < row.soonest then
                    row.soonest = time
                end
                if not row.lo or each < row.lo then
                    row.lo = each
                end
                if not row.hi or each > row.hi then
                    row.hi = each
                end
                local at = row.at[traderId]
                if not at then
                    at = { count = 0, units = 0, lo = each }
                    row.at[traderId] = at
                    row.traders = row.traders + 1
                end
                at.count, at.units = at.count + 1, at.units + stack
                if each < at.lo then
                    at.lo = each
                end
            end
        end
    end)
    return counted
end

---After both passes: the rows whose listings average a price for one inside the band.
---@param rows table[]
---@param lo number
---@param hi number|nil
---@return table[] kept each with its `avg`
function FinderUtils.MarketRows(rows, lo, hi)
    local kept = {}
    for _, row in ipairs(rows) do
        if row.units > 0 then
            row.avg = row.gold / row.units
            if InBand(row.avg, lo, hi) then
                kept[#kept + 1] = row
            end
        end
    end
    return kept
end

---The price bands ticked, as the one range a reading of the market is asked for.
---@param bands string[] members of BANDS; none: every band
---@return number lo
---@return number|nil hi nil: no upper end
function FinderUtils.BandRange(bands)
    local lo, hi, open = nil, nil, false
    for _, band in ipairs(bands) do
        local range = FinderUtils.BAND_RANGES[band]
        if range then
            lo = math.min(lo or range[1], range[1])
            if range[2] == nil then
                open = true
            else
                hi = math.max(hi or range[2], range[2])
            end
        end
    end
    if not lo then
        return FinderUtils.BAND_RANGES[FinderUtils.BANDS[1]][1], nil
    end
    return lo, (not open) and hi or nil
end

---@param each number a price for one
---@param bands string[] the bands ticked, in or out; none in: every band but those ticked out
---@return boolean the price lies in one of those ticked in, and in none of those ticked out
function FinderUtils.InBands(each, bands)
    if #bands == 0 then
        return true
    end
    local anyIn, inOne = false, false
    local length = #FinderUtils.NOT
    for _, tick in ipairs(bands) do
        local out = string.sub(tick, 1, length) == FinderUtils.NOT
        local range = FinderUtils.BAND_RANGES[out and string.sub(tick, length + 1) or tick]
        local inside = range ~= nil and InBand(each, range[1], range[2])
        if out then
            if inside then
                return false
            end
        else
            anyIn = true
            inOne = inOne or inside
        end
    end
    return inOne or not anyIn
end

FinderUtils.EVERY_BAND_LABEL = "10k and up"

---@param bands string[] the bands ticked
---@return string "10k and up", the one's label, "3 Price Bands", "Every Price but 1k - 10k"
function FinderUtils.BandsLabel(bands)
    local ins, outs = FinderUtils.SplitTicks(bands)
    local label = FinderUtils.EVERY_BAND_LABEL
    if #ins == 1 then
        label = FinderUtils.BAND_LABELS[ins[1]] or label
    elseif #ins > 1 then
        label = string.format("%d Price Bands", #ins)
    elseif #outs > 0 then
        label = "Every Price"
    end
    if #outs == 1 then
        label = label .. (#ins == 0 and " but " or ", not ") .. (FinderUtils.BAND_LABELS[outs[1]] or outs[1])
    elseif #outs > 1 then
        label = label .. string.format(#ins == 0 and " but %d Bands" or ", not %d", #outs)
    end
    return label
end

---The places an item has in a scan's item list.
---@param items string[] a scan's item list ("key;quality;name")
---@param key string the item
---@return table<integer, boolean>
function FinderUtils.ItemsOfKey(items, key)
    local prefix, set = key .. ";", {}
    local length = #prefix
    for position, text in ipairs(items) do
        if string.sub(text, 1, length) == prefix then
            set[position] = true
        end
    end
    return set
end

---One item's listings over every scan, each set against what the item goes for: is it a deal,
---and what do the listings together say.
---@param rows table[] the item's listings (own = true on the player's own); each gets margin (what it would leave, bought and sold on at the average) and deal
---@param tsc number|nil TSC's average for one
---@param guild number|nil the guilds' average for one
---@param guildSales integer the guilds' sales of it in the Days counted
---@param keepShare number
---@param rule table Deals.Rule's
---@return table { traders, lo, median, average, fromGuild, guildSales, fast, deals } lo and median: prices for one; average: what the margins were worked out from
function FinderUtils.JudgeListed(rows, tsc, guild, guildSales, keepShare, rule)
    local each, seen, traders, deals = {}, {}, 0, 0
    local floor = DealsUtils.Floor(guildSales, rule)
    local average, fromGuild = nil, false
    for _, row in ipairs(rows) do
        if not seen[row.trader] then
            seen[row.trader] = true
            traders = traders + 1
        end
        local margin, _marginTsc, marginGuild = DealsUtils.Judge(row.price, row.stack, tsc, guild, guildSales, keepShare)
        if row.own then
            -- The player's own listing is in the list, and is neither a deal to buy nor a price
            -- the others are measured by (before 0.20.1 it was both).
            row.margin, row.deal = nil, false
        else
            each[#each + 1] = row.price / math.max(1, row.stack)
            row.margin = margin
            row.deal = margin ~= nil and margin >= floor
            if row.deal then
                deals = deals + 1
            end
        end
        if average == nil and margin then
            -- The lower of the two averages there are, as a deal's Resale is.
            fromGuild = marginGuild ~= nil and margin == marginGuild
            average = fromGuild and guild or tsc
        end
    end
    table.sort(each)
    local median = nil
    if #each > 0 then
        local middle = math.floor((#each + 1) / 2)
        median = (#each % 2 == 1) and each[middle] or (each[middle] + each[middle + 1]) / 2
    end
    -- What the listings say it goes for, where that is less than the average, as the Market's
    -- index has it: each listing is a deal against that, not against an average a crowd of
    -- listings undercuts.
    local goes = average and FinderUtils.Going(each, average) or nil
    if goes then
        deals = 0
        for _, row in ipairs(rows) do
            if not row.own then
                row.margin = DealsUtils.Margin(row.price, row.stack, goes, keepShare)
                row.deal = row.margin >= floor
                if row.deal then
                    deals = deals + 1
                end
            end
        end
    end
    return { traders = traders, lo = each[1], median = median, average = goes or average, fromListed = goes ~= nil, listedOver = goes and average or nil, fromGuild = fromGuild,
        guildSales = guildSales or 0, fast = DealsUtils.Fast(guildSales, rule), deals = deals }
end

-- ---------------------------------------------------------------- the market as one table
--
-- One row an item, over every scan kept (FinderActions' index): how many are listed and for what,
-- what it goes for, how often the guilds sold it, and the best listing to buy where one would
-- leave gold. Three kinds of item are told apart, and are the view's first ticks (the user,
-- 2026-12-05: "We should have: the deals, fast sellers, scalp candidates ... We want to be
-- scalpable but sellable"):
--   deal    a listing of it is a deal (DealsUtils' rule, set against the other listings)
--   fast    the guilds sold it Fast seller from times or more in the Days counted
--   scalp   few enough are listed to buy them all and set the price, and it sells: see Scalp
-- The Market's Seen filter (0.30.0; the user, 2026-12-06: "There needs to be a way to filter by
-- recently seen and still be able to sort ... probably 30 minutes, 2 hours, 6 hours, 24 hours,
-- or week"): seconds, and how each reads in its dropdown.
FinderUtils.SEEN_CHOICES = { 1800, 7200, 21600, 86400, 604800 }
FinderUtils.SEEN_LABELS = { [1800] = "30 Minutes", [7200] = "2 Hours", [21600] = "6 Hours", [86400] = "24 Hours", [604800] = "1 Week" }
FinderUtils.SEEN_ANY_LABEL = "Seen Any Time"

---@param within integer|nil seconds; nil: any time
---@return string the choice as its dropdown says it
function FinderUtils.SeenLabel(within)
    local label = within and FinderUtils.SEEN_LABELS[within] or nil
    return label and ("Seen in " .. label) or FinderUtils.SEEN_ANY_LABEL
end

FinderUtils.KINDS = { "deal", "fast", "scalp" }
FinderUtils.KIND_LABELS = { deal = "Deals", fast = "Fast Sellers", scalp = "Scalp Candidates" }
FinderUtils.EVERY_KIND_LABEL = "Everything Listed"
-- A scalp candidate. All three are first figures, not measured.
FinderUtils.SCALP_MAX_LISTED = 5        -- listings of it over every scan kept: more cannot all be bought up
FinderUtils.SCALP_MIN_EACH = 10000      -- what one goes for: under it the trouble is not worth it
FinderUtils.SCALP_STALE_DAYS = 14       -- with no sale of it known, a listing up this long says it does not sell
-- What the table is ordered by, column by column (TableUtils.VIEW.trade's columns, in their order).
FinderUtils.TRADE_SORTS = { "count", "lo", "margin", "return", "sales", "seen" }

---Whether an item is one to buy up and set the price of.
---@param count integer its listings over every scan kept
---@param est number|false|nil what one goes for
---@param sold integer|nil the guilds' sales of it in the Days counted
---@param gone integer|nil listings of it seen to go between scans with time left, and bought
---@param soonest integer|nil when its listing nearest its end runs out: the one up the longest
---@param now integer
---@return boolean
function FinderUtils.Scalp(count, est, sold, gone, soonest, now)
    if count < 1 or count > FinderUtils.SCALP_MAX_LISTED or not est or est < FinderUtils.SCALP_MIN_EACH then
        return false
    end
    -- It is known to sell: then a listing that has sat is its seller's price, not the item.
    if (sold or 0) >= 1 or (gone or 0) >= 1 then
        return true
    end
    -- No sale of it is known (the average is TSC's): one that has sat for weeks says it does not sell.
    return soonest ~= nil and now - FinderUtils.ListedAt(soonest) < FinderUtils.SCALP_STALE_DAYS * 86400
end

---@param kinds string[] the kinds ticked, in or out
---@return string "Everything Listed", the one's label, "Deals + Fast Sellers" (both at once), "Fast Sellers, not Deals", "Everything but Deals"
function FinderUtils.KindsLabel(kinds)
    local ins, outs = FinderUtils.SplitTicks(kinds)
    if #ins + #outs == 0 then
        return FinderUtils.EVERY_KIND_LABEL
    end
    local labels, nots = {}, {}
    for index, kind in ipairs(ins) do
        labels[index] = FinderUtils.KIND_LABELS[kind] or kind
    end
    for index, kind in ipairs(outs) do
        nots[index] = FinderUtils.KIND_LABELS[kind] or kind
    end
    if #labels == 0 then
        return "Everything but " .. table.concat(nots, ", ")
    end
    return table.concat(labels, " + ") .. (#nots > 0 and (", not " .. table.concat(nots, ", ")) or "")
end

---What the scans say of an item, as the lines of its tooltip, in the order the user set
---(2026-12-06: "The fair price should be at the very top ... right below the fair price should
---be all lowest price, the seen time for that lowest price, and then the sales lines ... get rid
---of the oldest line ... remove the scalp information, just rename that as lowest ... For
---location, you can remove the prefix, so just show the city: guild name. Listed should be
---renamed as Listings"):
---  Fair Price: 50,000 (150,000)
---  Lowest: 20,000
---  Seen: 2 h ago
---  Mournhold: Kiosk Kings
---  Listings: 6
---Seen and the place are the cheapest listing's: where it is, and when that store was scanned.
---The guilds' sales follow (the callers'). The same lines beside a row of the Market and in an
---item's tooltip anywhere else. (Through 0.30.0: Listed, One and All, Oldest, Seen, Fair Price,
---Location. How long the oldest listing has been up and what all of them cost are in no line now.)
---@param row table { count, lo, est: number|nil|false } an item of the index
---@param info table { now, loWhere: string|nil (ScanUtils.PlaceLine), loSeen: integer|nil, fair: number|nil (in place of row.est), stack: integer|nil (how many the tooltip is of) }
---@return string[]
function FinderUtils.ItemWords(row, info)
    local lines = {
        GSL.TooltipUtils.FairLine(info.fair or row.est or nil, info.stack),
        "Lowest: " .. Gold(QueryUtils.Each(row.lo)),
    }
    if info.loSeen then
        lines[#lines + 1] = "Seen: " .. QueryUtils.Ago(math.max(0, info.now - info.loSeen))
    end
    if info.loWhere then
        lines[#lines + 1] = info.loWhere
    end
    lines[#lines + 1] = "Listings: " .. Gold(QueryUtils.Number(row.count))
    return lines
end

---What the screen says beside an item of the one table: ItemWords, then the guilds' sales.
---@param row table Finder.Trade's
---@param info table ItemWords', and { salesLines: string[]|nil, bare: boolean without a word on the guilds' sales: the item's own tooltip has them }
---@return string
function FinderUtils.TradeDetails(row, info)
    local lines = FinderUtils.ItemWords(row, info)
    if not info.bare then
        if info.salesLines and #info.salesLines > 0 then
            for _, line in ipairs(info.salesLines) do
                lines[#lines + 1] = line
            end
        else
            lines[#lines + 1] = "Sales: none on record"
        end
    end
    return table.concat(lines, "\n")
end

---@param mode string a member of MARKET_SORTS
---@param row table
---@return number the figure the mode orders by; higher comes first
function FinderUtils.MarketFigure(mode, row)
    if mode == "most" then
        return row.count
    elseif mode == "priceHigh" then
        return row.avg
    elseif mode == "priceLow" then
        return -row.avg
    end
    return -row.count
end

---The items a market list shows: cut to a trader and a name, in an order.
---@param rows table[] every item a reading found
---@param traderId integer|nil the items one trader lists, or nil for all
---@param words string[]|nil the search in effect
---@param mode string a member of MARKET_SORTS
---@param limit integer rows to show
---@return table[] shown best first
---@return integer matched
function FinderUtils.ShowMarket(rows, traderId, words, mode, limit)
    local matched = {}
    for _, row in ipairs(rows) do
        if (not traderId or row.at[traderId]) and (not words or QueryUtils.NameMatches(string.lower(row.name), words)) then
            matched[#matched + 1] = row
        end
    end
    table.sort(matched, function(a, b)
        local figureA, figureB = FinderUtils.MarketFigure(mode, a), FinderUtils.MarketFigure(mode, b)
        if figureA ~= figureB then
            return figureA > figureB
        end
        if a.avg ~= b.avg then
            return a.avg > b.avg
        end
        if a.name ~= b.name then
            return a.name < b.name
        end
        return a.key < b.key
    end)
    local shown = {}
    for index = 1, math.min(#matched, limit) do
        shown[index] = matched[index]
    end
    return shown, #matched
end

---An item's row on the market list: the figure the list is ordered by first.
---@param mode string a member of MARKET_SORTS
---@param row table
---@return string "3 listed  Alinor Bed  150k", "150,000  Alinor Bed  3 listed"
function FinderUtils.MarketLabel(mode, row)
    if mode == "priceHigh" or mode == "priceLow" then
        return string.format("%s  %s  %s listed", QueryUtils.Each(row.avg), row.name, QueryUtils.Number(row.count))
    end
    return string.format("%s listed  %s  %s", QueryUtils.Number(row.count), row.name, QueryUtils.Short(row.avg))
end

-- ---------------------------------------------------------------- words

---@param row table
---@return string "200 x Columbine"
local function Stack(row)
    return QueryUtils.Number(row.stack) .. " x " .. row.name
end

---A deal's row: the figure the list is ordered by, then the stack.
---@param mode string a member of DEAL_SORTS
---@param row table
---@return string "+16k  1 x Praxis: Alinor Bed", "+140%  ...", "12,000  ..."
function FinderUtils.DealLabel(mode, row)
    if mode == "return" then
        return string.format("+%d%%  %s", math.floor(row.margin / math.max(1, row.price) * 100 + 0.5), Stack(row))
    elseif mode == "price" then
        return QueryUtils.Number(row.price) .. "  " .. Stack(row)
    end
    return "+" .. QueryUtils.Short(row.margin) .. "  " .. Stack(row)
end

---A listing's row: the figure the list is ordered by, then the stack.
---@param mode string a member of LISTING_SORTS
---@param row table
---@return string "342  200 x Columbine", "68,400  200 x Columbine", "200 x Columbine  = 68,400"
function FinderUtils.ListingLabel(mode, row)
    if mode == "priceLow" then
        return QueryUtils.Number(row.price) .. "  " .. Stack(row)
    elseif mode == "quantity" then
        return Stack(row) .. "  = " .. QueryUtils.Number(row.price)
    end
    return QueryUtils.Each(row.price / math.max(1, row.stack)) .. "  " .. Stack(row)
end

---@param seconds number
---@return string how long a listing still runs: "40 min", "5 h", "12 d"
function FinderUtils.Left(seconds)
    seconds = math.max(0, tonumber(seconds) or 0)
    if seconds < 3600 then
        return string.format("%d min", math.floor(seconds / 60))
    elseif seconds < 2 * 86400 then
        return string.format("%d h", math.floor(seconds / 3600))
    end
    return string.format("%d d", math.floor(seconds / 86400))
end

---How old the scans are that a list was read from, for the header.
---@param scans integer
---@param newest integer when the newest of them ended
---@param oldest integer when the oldest did
---@param now integer
---@return string "3 h ago", "3 h to 2 d ago", "none"
function FinderUtils.ScannedText(scans, newest, oldest, now)
    if scans <= 0 then
        return "none"
    end
    local newText, oldText = QueryUtils.Ago(now - newest), QueryUtils.Ago(now - oldest)
    if scans == 1 or newText == oldText then
        return newText
    end
    return (string.gsub(newText, " ago$", "")) .. " to " .. oldText
end

---What an empty deals list says.
---@param scans integer scans read
---@param listings integer listings read
---@param threshold integer the margin a deal starts at
---@param averages boolean there was an average to judge by
---@return string
function FinderUtils.NoDealText(scans, listings, threshold, averages)
    if scans <= 0 then
        return FinderUtils.NO_SCANS_TEXT
    end
    if not averages then
        return "No average to judge by yet: your guilds' sales are still being read, and TSC Price Fetcher is not there or still loading."
    end
    return string.format("None of the %s listing(s) in %d scan(s) leaves %s gold or more (the Deal from setting).", QueryUtils.Number(listings), scans, QueryUtils.Number(threshold))
end

---What the screen says beside an item's row on the market list.
---@param row table
---@param info table { traders: { name, count, units, lo }[] cheapest first, scans: integer, tsc: number|nil, salesLines: string[]|nil, bare: boolean|nil no word on the guilds' sales }
---@return string
function FinderUtils.MarketDetails(row, info)
    local lines = {
        string.format("Listed: %s%s at %d of %d trader(s) scanned", Gold(QueryUtils.Number(row.count)), row.units ~= row.count and string.format(" (%s in all)", QueryUtils.Number(row.units)) or "",
            row.traders, info.scans),
    }
    if row.hi and row.lo and row.hi > row.lo then
        lines[#lines + 1] = string.format("For one: avg %s, %s - %s", Gold(QueryUtils.Each(row.avg)), QueryUtils.Each(row.lo), QueryUtils.Each(row.hi))
    else
        lines[#lines + 1] = "For one: " .. Gold(QueryUtils.Each(row.avg))
    end
    for index, trader in ipairs(info.traders) do
        if index > FinderUtils.MAX_TRADER_LINES then
            lines[#lines + 1] = string.format("and %d more trader(s)", #info.traders - FinderUtils.MAX_TRADER_LINES)
            break
        end
        lines[#lines + 1] = string.format("%s: %s %s %s", trader.name, QueryUtils.Number(trader.count), trader.count > 1 and "from" or "at", Gold(QueryUtils.Each(trader.lo)))
    end
    if info.tsc then
        lines[#lines + 1] = "TSC avg: " .. Gold(QueryUtils.Each(info.tsc))
    end
    if info.bare then
        return table.concat(lines, "\n")
    end
    lines[#lines + 1] = ""
    if info.salesLines and #info.salesLines > 0 then
        for _, line in ipairs(info.salesLines) do
            lines[#lines + 1] = line
        end
    else
        lines[#lines + 1] = "Sales: none on record"
    end
    return table.concat(lines, "\n")
end

---@param band string a member of BANDS
---@param scans integer
---@return string what an empty market list says
function FinderUtils.NoMarketText(band, scans)
    if scans <= 0 then
        return FinderUtils.NO_SCANS_TEXT
    end
    return string.format("No item listed in the %d scan(s) averages %s gold for one. Try another price band.", scans, FinderUtils.BAND_LABELS[band] or band)
end

---@param shown integer
---@param matched integer
---@param over integer listings a full reading left out
---@return string the header's count of a market list: "12 items", "300 of 600 items, more left out"
function FinderUtils.MarketCount(shown, matched, over)
    local plural = matched == 1 and "item" or "items"
    local text = shown < matched and string.format("%s of %s %s", QueryUtils.Number(shown), QueryUtils.Number(matched), plural) or string.format("%s %s", QueryUtils.Number(matched), plural)
    return over > 0 and (text .. ", more left out") or text
end

---What the screen says beside a listing's row.
---@param row table
---@param info table { traderName, scannedAt, sellerName, mine, tsc, guild, guildSales, marginTsc, marginGuild, threshold, salesLines }
---@param now integer
---@return string
function FinderUtils.Details(row, info, now)
    -- What the item goes for first, for as many as the listing is of (0.30.0, as an item's own lines: ItemWords).
    local lines = {}
    if info.fair then
        lines[1] = GSL.TooltipUtils.FairLine(info.fair, row.stack)
    end
    lines[#lines + 1] = "Price: " .. Gold(QueryUtils.Number(row.price))
    if row.stack > 1 then
        lines[#lines + 1] = string.format("For one: %s, stack of %s", Gold(QueryUtils.Each(row.price / row.stack)), QueryUtils.Number(row.stack))
    end
    -- Where it is, as an item's lines say it: the place, then the guild.
    lines[#lines + 1] = GSL.ScanUtils.PlaceLine(tostring(info.traderName), info.traderWhere)
    if info.mine then
        lines[#lines + 1] = "Your listing"
    elseif info.sellerName then
        lines[#lines + 1] = "Seller: " .. tostring(info.sellerName)
    end
    lines[#lines + 1] = string.format("Scanned %s, %s left", QueryUtils.Ago(now - (info.scannedAt or now)), FinderUtils.Left(row.expiry - now))
    -- A listing runs 30 days: what is left of it says how long it has been up.
    lines[#lines + 1] = "Listed " .. QueryUtils.Ago(math.max(0, now - FinderUtils.ListedAt(row.expiry)))
    if info.tsc then
        lines[#lines + 1] = "TSC avg: " .. Gold(QueryUtils.Each(info.tsc))
    end
    if info.guild then
        lines[#lines + 1] = string.format("Guild avg: %s (%s %s)", Gold(QueryUtils.Each(info.guild)), QueryUtils.Number(info.guildSales or 0), info.guildSales == 1 and "sale" or "sales")
    end
    if not info.mine then
        for _, line in ipairs(DealsUtils.Lines(info.marginTsc, info.marginGuild, info.threshold or 0) or {}) do
            lines[#lines + 1] = line
        end
    end
    -- A deal knows the other listings of its item over every scan (FinderUtils.SetAgainstOthers).
    if row.others then
        if row.others == 0 then
            lines[#lines + 1] = "No other listing of it in the scans."
        else
            lines[#lines + 1] = string.format("%s other listing(s) of it in the scans, from %s%s", QueryUtils.Number(row.others), Gold(QueryUtils.Each(row.otherLow or 0)),
                row.othersUnder > 0 and string.format("; %s under the average", QueryUtils.Number(row.othersUnder)) or "")
        end
        if row.fromListed then
            lines[#lines + 1] = string.format("Goes for what its listings ask, %s: %s%s%s net", Gold(QueryUtils.Each(row.average)), GOLD, DealsUtils.Signed(row.margin), OFF)
        end
    end
    if info.salesLines and #info.salesLines > 0 then
        lines[#lines + 1] = ""
        for _, line in ipairs(info.salesLines) do
            lines[#lines + 1] = line
        end
    end
    return table.concat(lines, "\n")
end

GSL.FinderUtils = FinderUtils
