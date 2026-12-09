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

-- The Market's empty table where its reading threw twice in a row (FinderActions, Finder.BuildThrew; gsl-hard,
-- 2026-12-07: the owner, about 01:15, "the market is taking a long time to read trader scans, seems frozen tbh").
FinderUtils.UNBUILT_TEXT = "The Market could not be built: its reading met an error twice. Export the log (Settings, Export Log) and send it; it is tried again when a scan changes or after a UI reload."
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
--   kinds       an item is each kind or not, one apart from the other: every kind ticked
--               must hold ("if I have deals and fast sellers checked, then it needs to meet
--               both of those criteria"); a kind has no tick out from 0.32.0 (below), where
--               through 0.31.0 none ticked out might hold
--   prices, categories   an item has one price band and one category: it must be in one of
--               those ticked in, where any is, and in none of those ticked out
-- and the three groups together, as before: all of them must let an item through.
-- (0.32.0: the kinds have two states again, ticked or not; the user, 2026-12-06: "The first filter
-- for deals, fast sellers, and scalp candidates can just be regular checkboxes. They don't need to
-- invert." His words of 2026-12-05 above are superseded for those three and stand for the
-- categories. Every kind ticked must still hold. A kind saved ticked out through 0.31.0 loads as
-- not ticked (Normalize), and one a reading is handed cuts nothing (Finder's TradeAsk).)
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

---@param state "in"|"out"|nil
---@return "in"|nil the state a press on a box of two states leads to (a kind's, from 0.32.0): ticked, then not
function FinderUtils.NextCheck(state)
    if state == nil then
        return "in"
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

---The names a list holds ticked in, of the names allowed, in the names' order: the ticks of boxes
---of two states. One ticked out is let go.
---@param list any what the options hold
---@param names string[]
---@return string[]
local function ChecksOf(list, names)
    local ticks = {}
    for _, name in ipairs(names) do
        if FinderUtils.TickOf(type(list) == "table" and list or nil, name) == "in" then
            ticks[#ticks + 1] = name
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
    -- A kind is ticked or not (0.32.0; three states through 0.31.0: one saved ticked out then
    -- loads as not ticked, and is saved so from here on).
    options.kinds = type(options.kinds) == "table" and ChecksOf(options.kinds, FinderUtils.KINDS) or { "deal" }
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
    local index = GSL.TscUtils.QualityIndex(quality)     -- (its quality's own triple, every item: gsl-tscline)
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
    local index = GSL.TscUtils.QualityIndex(quality)     -- (its quality's own triple, every item: gsl-tscline)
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
---@param t0 integer|nil the scan's t0 where it is in the packed form (StoreUtils.EachSale; QueryUtils.NextBlock's cursor.t0)
function FinderUtils.AddCandidates(top, block, traderId, now, skipSeller, estimateOf, keepShare, threshold, quickTop, quick, t0)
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
    end, t0)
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
        -- (gsl-close, 2026-12-07: a deal named as the trader row's own mark and the Market's word have it, by the one
        -- writers: "Rosin at 450 (200) +7.93K 32%, sells: week, fast"; through 0.40.0 "Rosin x200 +7,930 (32%), sells
        -- weekly, fast". The owner, 2026-12-07: "making sure all the values are correct and the same everywhere.")
        named[index] = string.format("%s %s %s%s%s", GSL.HandoffUtils.ListingWords(row.name, row.stack, row.price / math.max(1, row.stack)), QueryUtils.SignedGold(row.margin),
            QueryUtils.Percent(DealsUtils.Return(row.margin, row.price) or 0), (row.tier or 0) > 0 and (", sells: " .. DealsUtils.PaceWord(row.tier)) or "", row.fast and ", fast" or "")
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
---@param t0 integer|nil the scan's t0 where it is in the packed form (StoreUtils.EachSale; QueryUtils.NextBlock's cursor.t0)
function FinderUtils.AddListed(byText, byPosition, block, items, now, skip, t0)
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
    end, t0)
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

-- ---------------------------------------------------------------- the price: current listings first
--
-- 2026-12-06. The user: "I realized that our listing data is probably better than TSC because
-- it's more live. If I do a thorough job, spend the time, go to the major cities, and scan all
-- the listings, we know the current prices are more accurate for things that sell quickly than
-- TSC. I think TSC is only good for things that don't sell very frequently, but for things that
-- are selling all the time, our data is actually pretty much better." And: "when I see where
-- it's listed, though, the price and fair price sometimes don't seem to take into account all
-- the current listings that we've seen, especially the lower-priced listings. If there's a lot
-- of them, it should definitely affect the fair price and the price."
--
-- So an item's price is worked out from its current listings first, and its average (the lowest
-- of TSC's, the guilds' from three sales, and what vanished listings sold for: unchanged) is
-- what they are set against. This supersedes, for the Market's index, the rule of 2026-12-05
-- above (the average first, which listings could only lower, by the third cheapest of every
-- scan kept whatever its age): there three cheap listings set the price however many stood
-- above them, ten at 400 were passed over for three at 800, listings never raised a figure, an
-- item with no average had no price, and a scan 8 days old counted like today's. (GoingOf and
-- Going above still serve one item's listings and a deal's competition until those are moved
-- onto this rule.) The user's words of 2026-12-05 that still stand in it: "if those listings
-- have been up for a long time, then they might be too high"; one or two cheap listings are
-- deals, three are the price.
--
--   Current listings: those of other sellers in a scan no older than FRESH_S. One that asks
--   more than the average counts only if it was put up within YOUNG_S; with no average, only
--   those put up within YOUNG_S count.
--   Lined up cheapest first, the item goes for the listing a quarter of the way up the line
--   (QUARTER): in a market of undercutters the cheap end is what sells.
--   Against an average: with three or more at or under it, the quarter mark and the third
--   cheapest at the least; with fewer, the average stands, unless there are MIN_ALONE or more
--   and even the quarter mark is above it: then the quarter mark, RISE_CAP times the average at
--   the most. Two in all, neither a bargain, both at or under it: the dearer.
--   Where the listings lift the price above the average, they lift it no higher than its
--   ceiling: RISE_CAP times the average; and where MIN_SOLD or more sales of it are known (the
--   guilds' in the Days counted and the listings gone that count as sales: the confidence's
--   count), no higher than the third cheapest stands, nor above the average where that third is
--   at or under it (2026-12-06, fair-price, below).
--   Bargains (under BARGAIN_SHARE of the average) are set aside where there is a crowd of them
--   (CROWD, or a quarter of the line where that is more) and they are no more than half the
--   line; where they are most of the line they are the price.
--   With no average: MIN_ALONE or more give the quarter mark; one to four give the second
--   cheapest (the one alone where it stands alone), a price made by "few", which never makes a
--   deal mark or a scan's alert; none: no price.
--
-- 2026-12-06 (fair-price). The user: "I found another item where the fair price doesn't seem
-- correct at all. If I look at current listings and current sales for the Bewitched Sugar Skulls,
-- which you'll see in the logs, it looks like the fair price should have been 50 (based on the
-- number of sales and everything like that)." Its account: sold at 50,000, 50,000 and 30,000 by
-- the guilds and about 50,000 gone (an average of 43,333), 59 current listings from 40,000,
-- 40,000, 50,000, and 33 at 65,000 or more, the old unsold dear ones weighing more; the quarter
-- mark stood at 65,000, and RISE_CAP times 43,333 is 65,000: the Fair Price read 65,000, above
-- six of its seven known sales. Listings say what an item goes for where sales do not; where it
-- has known sales, unsold listings above those sales are a queue, not a price, so they lift the
-- price above what it sold for only as far as the cheapest few listings themselves stand above
-- it: the third cheapest, the one a seller has to undercut (three are the price, as ever). His
-- Sugar Skulls read 50,000. With fewer than MIN_SOLD known sales (TSC's long average alone may be
-- stale, which is what the lift is for) the ceiling is RISE_CAP times the average, as it was; and
-- a price at or under the average (his 10k case, part G below) is no lift and stands as it was.
FinderUtils.FRESH_S = 3 * 86400     -- a listing is current while the scan that holds it is no older than this
FinderUtils.YOUNG_S = 7 * 86400     -- a listing over the average, or of an item with none, counts only if put up within this
FinderUtils.QUARTER = 0.25          -- how far up the line of current listings, cheapest first, the item goes for
FinderUtils.MIN_ALONE = 5           -- from this many, current listings speak alone: with no average, or above it
FinderUtils.RISE_CAP = 1.5          -- listings lift a price to this share of the average at the most (MarketUtils.HOPEFUL_SHARE)
FinderUtils.MIN_SOLD = 3            -- from this many known sales the price is anchored on them (sales first, below; the three the guilds' average and the gone figure each ask: DealsUtils.MIN_GUILD_SALES, GoneUtils.MIN_SALES)
-- The most prices kept of one item while its listings are read: an item of thousands of
-- listings costs bounded work and memory. Its quarter mark is exact to four times this many
-- listings; past that it is priced by the dearest kept, which is at or under its quarter mark.
FinderUtils.LINE_MAX = 250
-- How a price with no average and one to four listings is marked where the index keeps how its prices were made (FinderUtils.MadeBy);
-- and, from 2026-12-07 (gsl-writconf), one of five or more with no average and fewer than MIN_SOLD known sales: listings alone (PriceOfLine).
FinderUtils.FEW = "few"

-- ---------------------------------------------------------------- sales first
--
-- 2026-12-06 (sales-first). The owner, about 22:37, of the four statements below as the router
-- wrote them to him: "I agree with your logic about the reasonable way of doing sales first and
-- everything ... it reads right to me, what you said." They supersede the fair-price ceiling
-- above (the third cheapest, over the lowest of the averages) where MIN_SOLD or more sales are
-- known; his Sugar Skulls read 50,000 by either, by the median now.
--   "Anchor on sales: with three or more recent known sales, the price is their median, pooled
--   across guild sales and vanished listings. Yours are 30, 45, 50, 50, 50, 60 and 81.5
--   thousand, so the median is 50,000. A median ignores the odd 30,000 sale and the 81,520 one
--   that may have been a cancellation."
--   "Listings can only pull down: several listings standing under the sales price mean it is
--   falling, so the price follows them. Listings above the sales price are a queue, not a price,
--   and never lift it."
--   "Age counts only on the cheap side: an old unsold listing at or under the sales price is
--   strong evidence the price is lower. An old unsold listing above it is evidence of nothing."
--   "Thin data stays as today: with fewer than three sales, the price comes from the listings
--   and TSC as it does now."
-- So: with MIN_SOLD or more known sales (SoldOf: the guilds' in the Days counted and the
-- listings gone that count as sales) the figure the rule is given is their median (SalesAnchor),
-- TSC's average takes no part in it, and the rule's ceiling is that figure itself (PriceOfLine:
-- bound "sales"): the bargains set aside, the third cheapest and the quarter mark by weight pull
-- it down as before, and nothing lifts it. A listing above the figure a line is set against (the
-- anchor; with fewer sales the average; with none at all the line's own quarter mark by count)
-- weighs one whatever its age (WeightAt, AloneWeight).
-- The guilds' sales are known to the index by their count, cheapest, dearest and mean (the
-- tooltip's totals, Query.Stats): the two ends enter the pool as they are and the rest as their
-- mean, which is exact for three sales or fewer (his Sugar Skulls'); the listings gone are
-- known one by one.

---The median of an item's known sales, pooled: the guilds' (by their count, cheapest, dearest and
---mean, the totals the ledger keeps: the cheapest and the dearest as they are, the others as the
---mean of the rest) and the listings gone that count as sales (each one's price for one).
---@param guildCount integer|nil the guilds' sales of it in the Days counted
---@param guildLo number|nil the cheapest of them, for one
---@param guildHi number|nil the dearest
---@param guildMean number|nil their mean, for one
---@param gone number[]|nil the gone ones' prices for one, any order (left as they are)
---@return number|nil median nil with none
function FinderUtils.SalesMedian(guildCount, guildLo, guildHi, guildMean, gone)
    local pool, size = FinderUtils.pool, 0
    -- (From the storage rework the guilds' older sales are folded lines, counted by their share of the
    -- Days counted: a count may be fractional, and the cheapest and dearest are of single sales alone.
    -- Rounded to whole sales; with no single sale known, every one enters at the mean.)
    guildCount = math.floor((guildCount or 0) + 0.5)
    if not guildLo or not guildHi then
        for _ = 1, guildMean and guildCount or 0 do
            size = size + 1
            pool[size] = guildMean
        end
        guildCount = 0
    end
    if guildCount >= 1 then
        size = size + 1
        pool[size] = guildLo
    end
    if guildCount >= 2 then
        size = size + 1
        pool[size] = guildHi
    end
    if guildCount >= 3 then
        local rest = (guildMean * guildCount - guildLo - guildHi) / (guildCount - 2)
        rest = math.floor(rest * 1000 + 0.5) / 1000     -- (a mean of thirds times three is not always whole)
        for _ = 3, guildCount do
            size = size + 1
            pool[size] = rest
        end
    end
    for _, each in ipairs(gone or {}) do
        size = size + 1
        pool[size] = each
    end
    for index = #pool, size + 1, -1 do
        pool[index] = nil
    end
    if size == 0 then
        return nil
    end
    table.sort(pool)
    local median = size % 2 == 1 and pool[(size + 1) / 2] or (pool[size / 2] + pool[size / 2 + 1]) / 2
    for index = size, 1, -1 do
        pool[index] = nil
    end
    return median
end
FinderUtils.pool = {}   -- (SalesMedian's: one table for every item, emptied after each)

---Whether an item's price is anchored on its known sales: MIN_SOLD or more of them, and no text that
---may be gear (gear of a name is one item over its kinds and levels, whose sales are each kind's: its
---figure stays the lowest of its levels' averages, and with MIN_SOLD or more sales listings still
---never lift it, PriceOfLine).
---@param text string the item's text
---@param sold integer SoldOf's
---@return boolean
function FinderUtils.Anchored(text, sold)
    return sold >= FinderUtils.MIN_SOLD and FinderUtils.GearName(text) == nil
end

-- ---------------------------------------------------------------- when TSC's figure counts
--
-- 2026-12-06 (sales-first, part 2). The owner, about 22:42: "I just realized that an issue with TSC is
-- that sometimes the prices don't actually reflect the same way that we are pricing items. What I mean by
-- that is the price might be for a totally different type of companion weapon, or it might be for a
-- generic health potion (without actually considering all the different aspects that make up that potion
-- or a poison, or stuff like that). Pretty much, sometimes the TSC data can be incorrect, so we'll need to
-- account for that, surely."
-- TSC keys a price by item id and quality alone (TSCPriceFetcher2's API.lua, GetPrice:
-- GetItemLinkItemId, GetItemLinkFunctionalQuality). Its figure takes no part in an item's average, in the
-- bound that picks would-be deals, or in the confidence figure where
--   generic: the Ledger's key tells apart items TSC's cannot (a made potion's or poison's effects, its
--            instance field; a Master Writ's requirements, its fields past that): TSC's figure is of a
--            mixed population; the tooltip's line says "(any kind)";
--   apart:   the item has evidence of its own (MIN_SOLD or more known sales: their median) and TSC's
--            figure is more than TSC_APART times it or under its share: "(differs)".
-- Otherwise it counts as before; an item TSC alone prices stays priced by TSC.
FinderUtils.TSC_APART = 2

---Whether an item's key tells it apart from other items of its id: a made potion's or poison's effects (its
---instance field), a Master Writ's requirements (its fields past that) and reward (its instance field). Such a key
---names its item alone, so neither TSC's figure of the id (TscGeneric) nor the guilds' sales of the id's other keys
---are the item's (FinderActions' guild figures: gsl-writconf, 2026-12-07; the owner's Master Provisioning Writ read
---52 sales in a week, every Master Provisioning Writ's, with none of its own).
---@param text string an item's text or key ("id:subtype:level:instance[:writ...];quality;name")
---@return boolean
function FinderUtils.KeyTellsKind(text)
    local key = string.match(text, "^[^;]*")
    local instance, more = string.match(key, "^%-?%d+:%-?%d+:%-?%d+:(%-?%d+)(.*)$")
    return (instance ~= nil and instance ~= "0") or (more ~= nil and more ~= "")
end

---@param text string an item's text or key ("id:subtype:level:instance[:writ...];quality;name")
---@return boolean the key tells apart items TSC's key (id and quality) cannot
function FinderUtils.TscGeneric(text)
    return FinderUtils.KeyTellsKind(text)
end

---What TSC's figure is for an item: nil where it counts; "generic" or "apart" where it is set aside.
---@param text string the item's text or key
---@param tsc number|nil TSC's figure, as the average takes it
---@param evidence number|nil what the item's own evidence says it goes for (the median of its known sales); nil: none
---@return string|nil
function FinderUtils.TscPart(text, tsc, evidence)
    if not tsc then
        return nil
    end
    if FinderUtils.TscGeneric(text) then
        return "generic"
    end
    if evidence and evidence > 0 and (tsc > evidence * FinderUtils.TSC_APART or tsc * FinderUtils.TSC_APART < evidence) then
        return "apart"
    end
    return nil
end

---What an item's price is anchored on: the median of its known sales, where MIN_SOLD or more are
---known (the same count as SoldOf's); nil with fewer (thin data: its averages, as before).
---@return number|nil anchor
function FinderUtils.SalesAnchor(guildCount, guildLo, guildHi, guildMean, gone)
    if FinderUtils.SoldOf(guildCount, gone and #gone or 0) < FinderUtils.MIN_SOLD then
        return nil
    end
    return FinderUtils.SalesMedian(guildCount, guildLo, guildHi, guildMean, gone)
end

---@param each number a listing's price for one
---@param scanAt integer when the scan that holds it ended
---@param expiry integer when it runs out (a listing runs 30 days: FinderUtils.ListedAt)
---@param average number|nil the item's average; nil where it has none
---@param now integer
---@return boolean the listing is current: one of those that say what the item goes for
function FinderUtils.IsCurrent(each, scanAt, expiry, average, now)
    if scanAt < now - FinderUtils.FRESH_S then
        return false
    end
    return (average ~= nil and each <= average) or FinderUtils.ListedAt(expiry) >= now - FinderUtils.YOUNG_S
end

-- ---------------------------------------------------------------- what an unsold listing says
--
-- 2026-12-06 (part G). The user: "Okay, some more reasoning about determining what the actual
-- price of an item is, the fair price. I think traders that have a low price which has been
-- listed for a long time, and that trader also gets a lot of traffic: we see that a lot of new
-- listings and listings being cancelled happen. Those are all multipliers for the weight of that
-- low-price item being relevant. I say this because some items, some players think, are worth a
-- lot without doing any research at all, and they are really good items. But so many people
-- think that there are a lot of low prices as well." And: "I saw an item that has 20 listings at
-- 10k. The majority of listings are between 20k and 45k, but then there are also a lot that are
-- 150k. The average price that we've determined and that is being shown to me is around 24k, but
-- given the presence of all the listings for 10k, the real price is 10k."
--
-- A listing still unsold is a price the market was offered and did not take. The longer it has
-- stood and the busier its trader, the more buyers passed it by: so each current listing weighs
--   WeightOf(age, traffic) = 1 + (age / AGE_UNIT_S) * traffic, WEIGHT_CAP at the most, 1 at the least
-- in whole WEIGHT_STEPs, where `age` is how long it had stood when its scan saw it (AgeOf) and
-- `traffic` its trader's listings that came and went a day against its size, as a share of
-- TRAFFIC_MID (Traffic; a trader with no figure weighs as average). A fresh listing weighs one
-- at any trader, so with every listing fresh the rule is the rule of current listings first as
-- it stood. (His words of 2026-12-05 on a DEAR listing up a long time, "they might be too high",
-- stand beside these: such a listing is no current listing at all, FinderUtils.IsCurrent; only a
-- listing at or under the average can be old and count, and it counts for more.)
FinderUtils.AGE_UNIT_S = 7 * 86400  -- a week unsold at a trader of average traffic adds one listing's weight (the week YOUNG_S calls a dear listing stale)
FinderUtils.WEIGHT_CAP = 4          -- one listing counts as four at the most: three weeks at an average trader, ten days at a busy one
FinderUtils.WEIGHT_STEP = 1 / 64    -- weights are whole 64ths, so their sums are exact in any order (an index put right adds them in another)
FinderUtils.TRAFFIC_MID = 0.1       -- average traffic: a tenth of a store's listings come and go a day (the user's 35 whole comparisons of 2026-12-05/06: median 0.11, 0.02 to 0.24)
FinderUtils.TRAFFIC_MOST = 3        -- three times the average at the most (his busiest comparison was 2.4 times it): a short window of a small store says little
FinderUtils.TRAFFIC_TAKEN = 5       -- a trader's newest comparisons it is reckoned from

---How long a listing had stood when a scan saw it: a listing runs 30 days, and the scan keeps
---when it runs out (the game's time remaining, read when its page was read). THE one age: the
---price rule weighs it and one item's Listings view shows it.
---@param scanAt integer|nil when the scan that holds it ended (a scan under way: when its page was read)
---@param expiry integer|nil when it runs out
---@return integer|nil seconds; nil without both
function FinderUtils.AgeOf(scanAt, expiry)
    if not scanAt or not expiry then
        return nil
    end
    return math.max(0, scanAt - FinderUtils.ListedAt(expiry))
end

---The line a trader's traffic must reach to count as busy: the lowest figure of the busiest third
---of the traders that have one (the traders rescanned), at least one of them. Relative, so that
---every player who rescans has busy traders (the demand study, reports/study-demand/report.md,
---section 2: a fixed line left a quiet world with none).
---@param figures number[] FinderUtils.Traffic of each trader that has a figure
---@return number|nil line nil where no trader has a figure
function FinderUtils.BusyLine(figures)
    local count = #figures
    if count == 0 then
        return nil
    end
    local sorted = {}
    for index = 1, count do
        sorted[index] = figures[index]
    end
    table.sort(sorted, function(a, b) return a > b end)
    return sorted[math.max(1, math.ceil(count / 3))]
end

---How busy a trader is, from the comparisons kept of its scans (GoneUtils: one a rescan, "gone,
---window,before,stayed,went,lapsed,new,flags"): the listings that went with time left (sold or
---taken down) and the new ones, half of each, a day, against the store's size, as a share of
---TRAFFIC_MID. Of its newest TRAFFIC_TAKEN comparisons together, leaving out one whose earlier
---scan stopped early (its "new" counts pages it never read) or of an empty store.
---@param comparisons string[]|nil the trader's comparisons as kept, the newest last
---@return number|nil traffic 1 average, 0 none, TRAFFIC_MOST at the most; nil: no figure (weigh as average)
function FinderUtils.Traffic(comparisons)
    local moved, exposure, taken = 0, 0, 0
    for index = #(comparisons or {}), 1, -1 do
        local one = GSL.GoneUtils.ReadComparison(comparisons[index])
        if one and not one.oldPartial and one.before > 0 then
            moved = moved + (one.went + one.new) / 2
            exposure = exposure + one.before * one.windowHours / 24
            taken = taken + 1
            if taken >= FinderUtils.TRAFFIC_TAKEN then
                break
            end
        end
    end
    if exposure <= 0 then
        return nil
    end
    return math.min(FinderUtils.TRAFFIC_MOST, moved / exposure / FinderUtils.TRAFFIC_MID)
end

---What one current listing counts for in the price rule and in confidence.
---@param age number|nil seconds it had stood (AgeOf); nil: as fresh
---@param traffic number|nil its trader's (Traffic); nil: average
---@return number weight 1 to WEIGHT_CAP, a whole number of WEIGHT_STEPs
function FinderUtils.WeightOf(age, traffic)
    local raw = 1 + math.max(0, age or 0) / FinderUtils.AGE_UNIT_S * (traffic or 1)
    local step = FinderUtils.WEIGHT_STEP
    return math.max(1, math.min(FinderUtils.WEIGHT_CAP, math.floor(raw / step + 0.5) * step))
end

---What one current listing counts for, set against the figure its line is read against
---(2026-12-06, sales-first: "Age counts only on the cheap side ... An old unsold listing above it
---is evidence of nothing."): one above that figure, whatever its age; at or under it, WeightOf.
---@param age number|nil
---@param traffic number|nil
---@param each number its price for one
---@param reference number|nil the figure: the anchor, or the average; nil: none (AloneWeight weighs such a line)
---@return number weight
function FinderUtils.WeightAt(age, traffic, each, reference)
    if reference and each > reference then
        return 1
    end
    return FinderUtils.WeightOf(age, traffic)
end

-- ---------------------------------------------------------------- listings left unsold
--
-- 2026-12-07 (gsl-writconf). James: "Interesting that writ sales kind of do imply a value for RITs. Feel like there
-- will be exceptions to it, though, which is why I'm so hesitant to bake this case into our pricing system." And: "Yeah,
-- the bug for counting sales on an item that never sold, based only on listings, should probably be low confidence."
-- His Master Provisioning Writ had no sale and no TSC price, one listing at 10,000 put up hours before, four at 20,000
-- and three at 25,000 unsold five to six days: the quarter mark of the eight read 20,000, a price nobody had paid.
-- Where an item's price rests on its listings alone (FinderUtils.ListingsAlone: no average of its own, no TSC price
-- and fewer than MIN_SOLD known sales of its own), a current listing that has stood unsold for days says only that the item goes for
-- less: it is a ceiling, not evidence of value. It takes no part in the line, its count or its weight; the price is
-- what the other listings say, no higher than the cheapest left unsold (UnderUnsold), and that cheapest where no other
-- is current. "For days" is UNSOLD_S at a store of average traffic, sooner at a busier one: the listing's weight
-- (WeightOf, age times traffic) reaches UNSOLD_WEIGHT. WeightOf rounds a weight to the nearest WEIGHT_STEP (1/64), so
-- at average traffic a listing counts as unsold from about 2 days 1 hour (exactly two days weighs 1.28125, just under
-- UNSOLD_WEIGHT's 1.2857). With an average known, age counts as before (WeightAt, AloneWeight).
FinderUtils.UNSOLD_S = 2 * 86400
FinderUtils.UNSOLD_WEIGHT = 1 + FinderUtils.UNSOLD_S / FinderUtils.AGE_UNIT_S

---@param weight number a current listing's weight (WeightOf of its age and its trader's traffic)
---@return boolean it has stood unsold for days: buyers have passed it by
function FinderUtils.Unsold(weight)
    return weight >= FinderUtils.UNSOLD_WEIGHT
end

---A price listings alone made, under the cheapest of its listings left unsold for days: no higher than that listing,
---and that listing's where the others make none or a dearer one (then a FEW price, which marks nothing).
---@param price number|nil what the other current listings say (PriceOfLine)
---@param how string|nil how they made it
---@param unsold number|nil the cheapest listing left unsold, for one; nil: none
---@return number|nil price
---@return string|nil how
function FinderUtils.UnderUnsold(price, how, unsold)
    if not unsold or (price and price <= unsold) then
        return price, how
    end
    return unsold, FinderUtils.FEW
end

---What a line with no average weighs (2026-12-06, sales-first): an old unsold listing says the
---price is under it, never at or above it, so a listing above the line's quarter mark by count
---weighs one and those at or under it their own weight. The quarter mark by weight then lies at
---or under the one by count. (Each listing weighs one at the least, so every listing at or under
---the mark by count is among the cheapest kept.)
---@param got number[] the cheapest kept, rising
---@param weights number[] their weights (WeightOf), beside them
---@param n integer the line's listings
---@return number w what the line weighs
function FinderUtils.AloneWeight(got, weights, n)
    local size = #got
    local mark = got[math.max(1, math.min(math.ceil(n * FinderUtils.QUARTER), size))]
    local w = n
    for index = 1, size do
        if got[index] > mark then
            break
        end
        w = w + weights[index] - 1
    end
    return w
end

---The line of an item's current listings that says what it goes for.
---(2026-12-06, part G: over the listings' weights, WeightOf. The bargains are set aside where
---there are CROWD of them or more by count, they weigh a quarter of the listings or more, and
---no more than half: where they weigh more than half they are most of the line and the price.
---With every weight one this is the count's rule of before: b >= max(CROWD, ceil(n / 4)), 2b <= n.)
---@param n integer its current listings
---@param b integer those of them under half the average (bargains); 0 with no average
---@param average number|nil
---@param w number|nil what the n weigh together; nil: n (each one)
---@param wb number|nil what the bargains weigh; nil: b
---@return integer m how many are in the line: all of them, or all but the bargains where those are set aside
---@return integer q the line's quarter mark by count (its place by weight is QuarterOf's)
---@return boolean aside the bargains are set aside
---@return number wm what the line weighs
function FinderUtils.LineOf(n, b, average, w, wb)
    w, wb = w or n, wb or b
    local aside = average ~= nil and b >= FinderUtils.CROWD and wb >= w * FinderUtils.QUARTER and 2 * wb <= w
    local m = aside and n - b or n
    return m, math.ceil(m * FinderUtils.QUARTER), aside, aside and w - wb or w
end

---Where the quarter mark of a line lies by weight: the listing, cheapest first, at which a
---quarter of the line's weight is reached (2026-12-06, part G). With every weight one it is the
---count's, ceil(m / 4).
---@param weights number[] the weights of the cheapest kept, rising by price
---@param skip integer how many of them are bargains set aside before the line begins
---@param wm number what the whole line weighs (LineOf)
---@param size integer how many are kept
---@return integer q the place in the line; where it lies past those kept, the dearest kept's
function FinderUtils.QuarterOf(weights, skip, wm, size)
    local target, sum = wm * FinderUtils.QUARTER, 0
    for index = skip + 1, size do
        sum = sum + weights[index]
        if sum >= target then
            return index - skip
        end
    end
    return size - skip
end

---What a line of current listings says the item goes for, from what a reading of the scans has
---in hand of it: FinderUtils.PriceOf is this over a list of prices.
---@param m integer how many are in the line (FinderUtils.LineOf)
---@param average number|nil the lowest of the averages there are
---@param first number|nil the line's cheapest
---@param second number|nil
---@param third number|nil
---@param far number|nil the one at the quarter mark where that is past the third; for an item past LINE_MAX the dearest kept
---@param q integer|nil where the quarter mark lies (QuarterOf, by weight); nil: by count, ceil(m / 4). From MIN_ALONE listings never the first: one listing never makes or lifts a price alone
---@param steps table|nil filled, where given, with the rule's steps (read-only: gsl-explain, part B): q, atQuarter, first, second, third, far, branch, raw, capped, result, how; and (fair-price) sold, ceiling, bound
---@param sold integer|nil sales of it known: the guilds' in the Days counted and the listings gone that count as sales (the confidence's count); nil: none
---@return number|nil price nil: nothing is known
---@return string|nil how "listed": the listings made it; "average": the average stands; "few": no average, the listings alone (ListingsAlone); nil with no price
---(The branches, named as an item's account in the log names them (ExplainUtils): `alone` the quarter
---mark of five or more with no average (a FEW price); `few` one to four and no average; `none` nothing; `third` the
---third cheapest; `quarter` the quarter mark past the third; `over` the quarter mark above the average;
---`two` the dearer of two; `average` the average stands. `raw` the listings' figure before the
---ceiling, `capped` whether the ceiling took it; `ceiling` the most the listings may lift the price
---to, `bound` which bound that is: `rise` RISE_CAP times the average, `sales` the third cheapest
---(or the average) where MIN_SOLD or more sales are known, `sold` that count.)
function FinderUtils.PriceOfLine(m, average, first, second, third, far, q, steps, sold)
    q = q or math.ceil(m * FinderUtils.QUARTER)
    if q < 2 and m >= FinderUtils.MIN_ALONE then
        q = 2
    end
    local atQuarter = (q == 1 and first) or (q == 2 and second) or (q == 3 and third) or (q > 3 and far) or nil
    local price, how, branch, raw = nil, nil, "none", nil
    -- The most the listings may lift the price to: RISE_CAP times the average; with MIN_SOLD or
    -- more known sales, no higher than the third cheapest stands, nor above the average where the
    -- third is at or under it (2026-12-06, fair-price: unsold listings above what it sold for are
    -- a queue, not a price).
    -- (2026-12-06, sales-first: with MIN_SOLD or more known sales the figure given is their median,
    -- SalesAnchor, and nothing lifts the price above it: the ceiling is the figure itself. Through
    -- 0.33.8 it was the third cheapest, where that was under RISE_CAP times the average.)
    local ceiling, bound = nil, nil
    if average then
        ceiling, bound = average * FinderUtils.RISE_CAP, "rise"
        if (sold or 0) >= FinderUtils.MIN_SOLD then
            ceiling, bound = average, "sales"
        end
    end
    if not average then
        -- (gsl-writconf, 2026-12-07: with no average, TSC's included, and fewer than MIN_SOLD known sales, the
        -- listings alone made it, however many: a FEW price, which marks nothing, no deal, alert or scalp candidate
        -- (FinderUtils.ListingsAlone). James: "the bug for counting sales on an item that never sold, based only on
        -- listings, should probably be low confidence". Through 0.46.0 five or more such listings made a price the
        -- Market marked deals by: the owner's Master Provisioning Writ, 10,000 against 20,000, 84%. Through the
        -- chunk's review one sale made it such a price again: the review's case, the same listings and one sale at
        -- 15,000, read 20,000, confidence 44 and an 84% deal. One or two sales make no average; three do, and three
        -- known sales of its own are no listings alone where no average is made of them (gear: no sales anchor).)
        if m >= FinderUtils.MIN_ALONE then
            local alone = FinderUtils.ListingsAlone(nil, false, sold)
            price, how, branch = atQuarter or nil, atQuarter and (alone and FinderUtils.FEW or "listed") or nil, "alone"
        elseif m >= 1 then
            price, how, branch = second or first, "few", "few"
        end
    elseif third and third <= average then
        -- Three or more at or under the average: the quarter mark, the third cheapest at the least.
        raw = q > FinderUtils.CROWD and far or (q <= FinderUtils.CROWD and third) or nil
        if not raw then
            price, how, branch = average, "average", "average"
        else
            price, how, branch = raw <= average and raw or math.min(raw, ceiling), "listed", q > FinderUtils.CROWD and "quarter" or "third"
            how = (raw > average and price == average) and "average" or how     -- (lifted no higher than the average: the average stands)
        end
    elseif m >= FinderUtils.MIN_ALONE then
        -- Fewer than three at or under it: the average stands, unless even the quarter mark is above it.
        if atQuarter and atQuarter > average then
            raw = atQuarter
            price, how, branch = math.min(atQuarter, ceiling), "listed", "over"
            how = price == average and "average" or how
        else
            price, how, branch = average, "average", "average"
        end
    elseif m == 2 and second and second <= average and first >= average * GSL.MarketUtils.BARGAIN_SHARE then
        price, how, branch = second, "listed", "two"     -- two in all, neither a bargain, none above the average: the dearer
    else
        price, how, branch = average, "average", "average"
    end
    if steps then
        steps.q, steps.atQuarter, steps.first, steps.second, steps.third, steps.far = q, atQuarter, first, second, third, far
        steps.branch, steps.raw, steps.capped, steps.result, steps.how = branch, raw, raw ~= nil and price ~= raw, price, how
        steps.sold, steps.ceiling, steps.bound = sold, ceiling, bound
        steps.anchor = bound == "sales" and average or nil     -- (sales-first: the median it was anchored on)
    end
    return price, how
end

---THE price of an item: what its current listings and its average say it goes for. One
---function for every surface that has an item's current prices in hand; the Market's index
---gathers the same few figures as it reads the scans and asks PriceOfLine.
---@param prices number[] the prices for one of its current listings (FinderUtils.IsCurrent), rising
---@param average number|nil the lowest of the averages there are; nil where it has none
---@param weights number[]|nil each listing's weight, beside its price (WeightOf of its AgeOf and its trader's Traffic); nil: one each
---@return number|nil price nil: nothing is known (no average and nothing current)
---@param steps table|nil filled with the rule's steps where given (PriceOfKept, PriceOfLine; read-only: an item's account in the log, gsl-explain part B)
---@param sold integer|nil sales of it known (FinderUtils.PriceOfLine)
---@return string|nil how "listed", "average" or "few" (FinderUtils.PriceOfLine)
function FinderUtils.PriceOf(prices, average, weights, steps, sold)
    local n, b = #prices, 0
    if average then
        local under = average * GSL.MarketUtils.BARGAIN_SHARE
        while b < n and prices[b + 1] < under do
            b = b + 1
        end
    end
    local w, wb = nil, nil
    if weights then
        w, wb = 0, 0
        for index = 1, n do
            w = w + weights[index]
            if index <= b then
                wb = wb + weights[index]
            end
        end
    end
    return FinderUtils.PriceOfKept(prices, n, b, average, weights, w, wb, steps, sold)
end

---The same from the cheapest kept of an item's current listings, where they may be cut short
---at LINE_MAX. An item past that bound is priced by the dearest kept of its line, which is at
---or under its quarter mark: the cautious side for a buyer. Where even its line's third lies
---past what was kept (the prices kept are bargains set aside), nothing of the line is in hand
---and its average stands (PriceOfLine).
---@param got number[] its cheapest current prices, rising: every one, or the cheapest LINE_MAX
---@param n integer its current listings
---@param b integer those of them under half the average
---@param average number|nil
---@param weights number[]|nil the weights of those kept, beside them; nil: one each
---@param w number|nil what the n weigh together (nil: n)
---@param wb number|nil what the bargains weigh (nil: b)
---@return number|nil price
---@return string|nil how
---@param steps table|nil filled, where given, with n, b, w, wb, m, qCount (the quarter mark by count), aside, wm, skip, qw (by weight), and PriceOfLine's
---@param sold integer|nil sales of it known (FinderUtils.PriceOfLine)
function FinderUtils.PriceOfKept(got, n, b, average, weights, w, wb, steps, sold)
    if weights and not average and #got > 0 then
        w = FinderUtils.AloneWeight(got, weights, n)     -- (sales-first: with no average, old dear listings say nothing)
    end
    local m, q, aside, wm = FinderUtils.LineOf(n, b, average, w, wb)
    local skip, size = aside and b or 0, #got
    local qCount = q
    if weights then
        q = FinderUtils.QuarterOf(weights, skip, wm, size)
    end
    if steps then
        steps.n, steps.b, steps.w, steps.wb, steps.m, steps.qCount, steps.aside, steps.wm, steps.skip, steps.qw = n, b, w or n, wb or b, m, qCount, aside, wm, skip, weights and q or nil
    end
    return FinderUtils.PriceOfLine(m, average, got[skip + 1], got[skip + 2], got[skip + 3], q > FinderUtils.CROWD and got[math.min(skip + q, size)] or nil, q, steps, sold)
end

---One more price into the cheapest kept of an item's line, rising: as many as are wanted, and
---LINE_MAX at the most.
---(2026-12-06, part G: with `weights`, each price's weight is kept beside it, in its place.)
---@param got number[]
---@param each number
---@param want integer
---@param weights number[]|nil the weights of those kept, beside them
---@param weight number|nil this one's
function FinderUtils.KeepLine(got, each, want, weights, weight)
    local size = #got
    if want > FinderUtils.LINE_MAX then
        want = FinderUtils.LINE_MAX
    end
    if size >= want then
        if each >= got[size] then
            return
        end
        got[size] = nil     -- (its weight's place is taken by the one moved or put in below)
        size = size - 1
    end
    local at = size + 1
    while at > 1 and got[at - 1] > each do
        got[at] = got[at - 1]
        if weights then
            weights[at] = weights[at - 1]
        end
        at = at - 1
    end
    got[at] = each
    if weights then
        weights[at] = weight
    end
end

---Every key's line as KeepLine keeps it, in flat arrays for all of them (gsl-lean, 2026-12-08; James, 2026-12-08, on the
---index building's memory: "it shouldn't be trying to target anything. It should just literally be trying to minimize
---it as much as possible"): one linked list a key, the dearest first (`head`, `after`), with `price` and `weight` a
---place and `size` a key, read out rising into one pair of lists for the readers of KeepLine's (Read). Through 0.51.0
---the index's building held two tables a key, 10,758 at the owner's bench. test/lean_parts.lua holds it to KeepLine.
---@return table lines { Begin(key), Keep(key, each, want, weight), Read(key), Drop(key) }
function FinderUtils.NewLines()
    local lines = { head = {}, size = {}, price = {}, weight = {}, after = {}, places = 0, got = {}, gw = {} }
    ---A key met: from here it reads as a line, with or without a price kept (KeepLine's list made empty).
    ---@param key integer
    function lines.Begin(key)
        lines.size[key] = lines.size[key] or 0
    end
    ---KeepLine into a begun key's list: one more price, rising, as many as are wanted and LINE_MAX at the most; an
    ---equal price after those kept before it, and a full list's dearest (the last kept of the dearest) let go.
    ---@param key integer
    ---@param each number
    ---@param want integer
    ---@param weight number
    function lines.Keep(key, each, want, weight)
        local size = lines.size[key]
        if want > FinderUtils.LINE_MAX then
            want = FinderUtils.LINE_MAX
        end
        local place
        if size >= want then
            place = lines.head[key]
            if each >= lines.price[place] then
                return
            end
            lines.head[key], size = lines.after[place], size - 1
        else
            place = lines.places + 1
            lines.places = place
        end
        local before, at = nil, lines.head[key]
        while at and lines.price[at] > each do
            before, at = at, lines.after[at]
        end
        lines.price[place], lines.weight[place], lines.after[place] = each, weight, at
        if before then
            lines.after[before] = place
        else
            lines.head[key] = place
        end
        lines.size[key] = size + 1
    end
    ---A key's list as KeepLine's readers take it: its prices rising and their weights, in the one pair of lists
    ---(filled anew at each asking: a reader keeps neither).
    ---@param key integer
    ---@return number[]|nil got nil where the key was never begun
    ---@return number[]|nil weights
    function lines.Read(key)
        local size = lines.size[key]
        if not size then
            return nil, nil
        end
        local got, gw, at = lines.got, lines.gw, lines.head[key]
        for place = size, 1, -1 do
            got[place], gw[place], at = lines.price[at], lines.weight[at], lines.after[at]
        end
        for place = #got, size + 1, -1 do
            got[place], gw[place] = nil, nil
        end
        return got, gw
    end
    ---A key let go: it reads as none (its places stay unused in the arrays until they go).
    ---@param key integer
    function lines.Drop(key)
        lines.size[key], lines.head[key] = nil, nil
    end
    return lines
end

---NewListed's counts of many deals, in flat arrays by a deal's number (gsl-lean, 2026-12-08): read into the one scratch
---table of NewListed's shape for CountListed and SetAgainstOthers, and written back. Its lists hold CROWD (three) at
---the most, the three places a deal the arrays keep. Through 0.51.0 the index's building held three tables a deal,
---some 6,600 at the owner's bench. test/lean_parts.lua holds it to NewListed and CountListed.
---@return table set { at = {} (free for the caller: [item] = its deal's number), Begin(j, average), Read(j), Write(j) }
function FinderUtils.NewListedSet()
    assert(FinderUtils.CROWD == 3)
    local set = { at = {}, average = {}, count = {}, under = {}, lo = {}, loCount = {}, nextLo = {},
        low1 = {}, low2 = {}, low3 = {}, band1 = {}, band2 = {}, band3 = {}, scratch = { low = {}, band = {} } }
    local blank = FinderUtils.NewListed(0)
    ---@param j integer
    ---@return table NewListed's shape, the one scratch table, holding deal j's counts
    function set.Read(j)
        local one = set.scratch
        one.average, one.count, one.under, one.lo, one.loCount, one.nextLo = set.average[j], set.count[j], set.under[j], set.lo[j], set.loCount[j], set.nextLo[j]
        one.low[1], one.low[2], one.low[3] = set.low1[j], set.low2[j], set.low3[j]
        one.band[1], one.band[2], one.band[3] = set.band1[j], set.band2[j], set.band3[j]
        return one
    end
    ---The scratch table written back as deal j's counts.
    ---@param j integer
    function set.Write(j)
        local one = set.scratch
        set.average[j], set.count[j], set.under[j], set.lo[j], set.loCount[j], set.nextLo[j] = one.average, one.count, one.under, one.lo, one.loCount, one.nextLo
        set.low1[j], set.low2[j], set.low3[j] = one.low[1], one.low[2], one.low[3]
        set.band1[j], set.band2[j], set.band3[j] = one.band[1], one.band[2], one.band[3]
    end
    ---Deal j begun as NewListed begins one: nothing counted, its lists empty.
    ---@param j integer
    ---@param average number
    function set.Begin(j, average)
        set.average[j], set.count[j], set.under[j], set.lo[j], set.loCount[j], set.nextLo[j] = average, blank.count, blank.under, blank.lo, blank.loCount, blank.nextLo
        set.low1[j], set.low2[j], set.low3[j], set.band1[j], set.band2[j], set.band3[j] = nil, nil, nil, nil, nil, nil
    end
    return set
end

---How an item's price was made, from what the Market's index keeps beside it: the number that
---holds its basis (FinderUtils.PackBasis; the item's `traders`, a level's `rankBasis`) says how,
---and `avg` holds the average of an item whose listings made another figure.
---(Through a2c2fa0 `avg` alone said it, with `false` for the listings alone and FinderUtils.FEW
---for one to four listings and no average: 3,107 such marks of 14,293 items cost 0.10 MB held,
---and went into the packed number, which costs nothing more. The answers are the same.)
---@param entry number|nil the item's `avg`: its average, where its current listings made another figure of it
---@param packed number|nil the item's packed basis (FinderUtils.PackBasis); nil: nothing is kept of how
---@return string how "average", "listed" or "few"
---@return number|nil average the item's average, where its price is another figure
---@return boolean anchored its price is anchored on its known sales (sales-first)
function FinderUtils.MadeBy(entry, packed)
    local _traders, _figure, how, _hasTsc, anchored, tscAside = FinderUtils.Basis(packed)
    return how, how == "listed" and entry or nil, anchored, tscAside
end

-- ---------------------------------------------------------------- confidence
--
-- How far a price can be trusted, as a whole percentage (2026-12-06; the user: "I also think the
-- listed/the listings column should be transformed into a confidence level, which is based on
-- the number of sales we've seen or inferred, and also the number of listings that we've seen
-- recently, as well as our historical averages", and of its column, at 15:00 the same day: "I
-- think you should use a symbol for confidence ... because it'll be a two-digit percentage").
-- Three kinds of evidence, added up:
--   current listings (FinderUtils.IsCurrent): CONF_EACH for each, to CONF_MOST of them
--   sales seen or inferred (the guilds' sales of it plus listings that probably sold): the same
--   an outside average (TSC has one): CONF_TSC
-- CONF_CAP at the most, 1 at the least: an item with a price always has a figure, and one with
-- no price has none (the caller's: the function is asked only of an item with a price). So a
-- price made of one to four listings and no average reads 4 to 16.
FinderUtils.CONF_EACH = 4       -- for one current listing, and for one sale

---Sales seen or inferred, for the confidence figure (gsl-miss, 2026-12-06): the guilds' sales of the
---item in the Days counted, plus its listings that went and count as sales (GoneUtils.CountsAsSale:
---probably sold, at another guild's trader, in the gone figure's stretch). The one sum the index
---(Settled, Levels) and an item's own read (Finder.ReadItem) take, of the same two inputs. Through
---0.33.6 the index added every listing gone at a kept scan's trader, any age and "a cheaper one
---stayed" included, and the read none: the owner's Sugar Skulls read 92 in the Market and 72 in
---its own account (`idxGone=5`, `likely=3`). README: "4 for each sale (up to ten: your guilds'
---sales in the Days counted plus listings seen to go between scans)".
---@param guildSales integer|nil
---@param goneSold integer|nil
---@return integer
function FinderUtils.SoldOf(guildSales, goneSold)
    return (guildSales or 0) + (goneSold or 0)
end
FinderUtils.CONF_MOST = 10      -- listings, and sales, counted at the most
FinderUtils.CONF_TSC = 20       -- for a TSC average
FinderUtils.CONF_CAP = 99       -- two digits (the user: "a two-digit percentage")
-- Where a band begins, for the figure's colour: under 40, 40 to 69, 70 to 89, 90 and over.
FinderUtils.CONF_BANDS = { 40, 70, 90 }

-- (2026-12-06, part G. The user: "Also, I know I mentioned that that should come into
-- determining the fair price, but it should also be related to our confidence as well." So the
-- listings' part is by what the current listings WEIGH (FinderUtils.WeightOf: a listing up long
-- at a busy trader counts for more than a fresh one at a quiet one), CONF_EACH a listing's worth
-- to CONF_MOST listings' worth, and the sum is rounded to a whole figure, halves up. A price
-- resting on many old listings at busy traders reads surer than one on a few fresh ones. With
-- every weight one it is the count of before.)
---@param current number what the item's current listings weigh together (of gear: of the level); with every weight one, their count
---@param sales integer sales of it seen or inferred: the guilds' sales plus listings that probably sold
---@param hasTsc boolean|nil TSC has an average for it
---@param average number|false|nil the item's average, of its own or TSC's (the price rule's); nil or false: none
---@return integer figure 1 to 99, for an item with a price
function FinderUtils.Confidence(current, sales, hasTsc, average)
    local most = FinderUtils.CONF_MOST
    local figure = FinderUtils.CONF_EACH * (math.min(current, most) + math.min(sales, most)) + (hasTsc and FinderUtils.CONF_TSC or 0)
    if FinderUtils.ListingsAlone(average, hasTsc, sales) then
        figure = math.min(figure, FinderUtils.CONF_ALONE_MOST)
    end
    return math.max(1, math.min(FinderUtils.CONF_CAP, math.floor(figure + 0.5)))
end

-- (gsl-writconf, 2026-12-07. James: "Yeah, the bug for counting sales on an item that never sold, based only on
-- listings, should probably be low confidence." Listings say what sellers ask, never what a buyer paid: a price
-- with no average of the item's own, no TSC average and fewer than MIN_SOLD known sales rests on listings alone, and
-- its figure stays under the first band, however many listings there are; one or two sales add their part, 4 each,
-- within it. Through 0.46.0 ten
-- listings read 40, the first band's start; through the chunk's review one sale lifted the cap.)
FinderUtils.CONF_ALONE_MOST = FinderUtils.CONF_BANDS[1] - 1

---Whether what is known of an item's price is its listings alone: no average of its own (the guilds' from
---MIN_GUILD_SALES sales, the gone figure from GoneUtils.MIN_SALES, the sales anchor from MIN_SOLD: one or two sales
---make none), no TSC average that counts, and fewer than MIN_SOLD known sales of its own (SoldOf's count: the guilds'
---and the listings gone that count). So an average of its own, or the sales to make one, takes three sales for every
---kind of item, gear included, which has no sales anchor (Anchored). The one test of it: the confidence's cap (Confidence), the price rule's
---FEW (PriceOfLine's branch with no average) and the listings left unsold for days (Unsold, UnderUnsold; the index's
---and Finder.ReadItem's) all follow it. A sale of such an item still counts where the rules count one: the item's
---sales, the confidence's sales part under the cap, and from two of them a sell rate.
---(gsl-writconf's fix round, 2026-12-07: was "no sale seen or inferred", and one sale switched the rule off; then
---"no average", and gear with four known sales, two of the guilds' and two gone, lost its listed price and deals.)
---@param average number|false|nil the item's average, of its own or TSC's (the price rule's); nil or false: none
---@param hasTsc boolean|nil TSC has an average of it that counts
---@param ownSold integer|nil its known sales (FinderUtils.SoldOf: the guilds' in the Days counted and the listings gone that count); nil: none
---@return boolean
function FinderUtils.ListingsAlone(average, hasTsc, ownSold)
    return not average and not hasTsc and (ownSold or 0) < FinderUtils.MIN_SOLD
end

---@param figure integer|nil FinderUtils.Confidence's; nil where there is no price
---@return integer band 0 with no figure; 1 under 40, 2 from 40 to 69, 3 from 70 to 89, 4 from 90 (for its colour: grey, white, green, blue, purple)
function FinderUtils.ConfidenceBand(figure)
    if not figure then
        return 0
    end
    local band = 1
    for _, from in ipairs(FinderUtils.CONF_BANDS) do
        if figure >= from then
            band = band + 1
        end
    end
    return band
end

-- What the Market's index keeps of the basis of a price, with no list of its own: packed into
-- the number it keeps of an item's traders (the index's `traders`; for a level of gear that is
-- not its item's own, `rankBasis`, with no traders). Low part: the traders; above it the
-- confidence figure (0: none, the item has no price), how the price was made, and whether TSC
-- has an average. EVERY reader of that number goes through this pair; a building adds 1 to the
-- packed number for one more trader, which is one more of its low part.
FinderUtils.BASIS_SPAN = 4096       -- room for the traders (no more scans than that are kept)
local BASIS_HOW = { [0] = "average", [1] = "listed", [2] = FinderUtils.FEW, average = 0, listed = 1, [FinderUtils.FEW] = 2 }

---@param traders integer|nil how many traders list the item
---@param figure integer|nil its confidence (FinderUtils.Confidence); nil: none
---@param how string|nil "listed" or "few" (FinderUtils.PriceOfLine's); nil or "average": the average itself, or nothing
---@param hasTsc boolean|nil TSC has an average for it
---@param anchored boolean|nil its price is anchored on its known sales (FinderUtils.Anchored; 2026-12-06, sales-first)
---@return number packed
---@param tscAside string|nil "generic" or "apart": TSC's figure set aside (FinderUtils.TscPart; sales-first part 2)
function FinderUtils.PackBasis(traders, figure, how, hasTsc, anchored, tscAside)
    local span = FinderUtils.BASIS_SPAN
    return math.min(traders or 0, span - 1) + span * (math.min(figure or 0, FinderUtils.CONF_CAP) + 128 * ((BASIS_HOW[how or "average"] or 0) + (hasTsc and 4 or 0) + (anchored and 8 or 0)
        + (tscAside == "generic" and 16 or tscAside == "apart" and 32 or 0)))
end

---@param packed number|nil FinderUtils.PackBasis's; nil reads as nothing packed
---@return integer traders
---@return integer|nil figure the confidence; nil where there is none (no price)
---@return string how "average", "listed" or "few"
---@return boolean hasTsc
---@return boolean anchored
function FinderUtils.Basis(packed)
    packed = packed or 0
    local span, floor = FinderUtils.BASIS_SPAN, math.floor
    local above = floor(packed / span)
    local marks = floor(above / 128)
    local figure = above - marks * 128
    local aside = marks % 64 >= 32 and "apart" or marks % 32 >= 16 and "generic" or nil
    return packed - above * span, figure > 0 and figure or nil, BASIS_HOW[marks % 4] or "average", marks % 8 >= 4, marks % 16 >= 8, aside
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

-- ---------------------------------------------------------------- the listing that represents an item
--
-- A row of the Market is represented by the listing of its item that leaves the most as a whole:
-- what one goes for, less the fee and the trader's cut, less its price for one, times its stack
-- (DealsUtils.Margin). 0.32.0; the user, 2026-12-06: "the one that represents the stack should
-- actually be the most profitable. The largest lump-sum profit item should be the one
-- representing it. I noticed that discrepancy because I was seeing a lowest-priced item, but it
-- only had a multiplier of 2 items, even though the profit number was huge. I had to dig into it
-- to see where the listings were to notice that there was another, way more profitable listing
-- because it had 100 of the same item", and: "The item that represents a row should be the most
-- profitable item rather than the lowest price, which means that all the rest of the data
-- should also be correct, like the trader and the location for the most profitable one rather
-- than the lowest price". (Through 0.31.0 the cheapest represented it; that stands where the
-- item goes for nothing known or no listing of it leaves anything, and the index keeps the
-- lowest price as before for what leans on it.)
--
-- Which one that is depends on what the item goes for, and that is known for certain only at the
-- end of a building. But one listing besides the cheapest (lo, loStack, loAt) is enough to keep
-- an eye on, its rival, and it is found as the scans are read, whatever the item goes for in
-- the end: three listings under what an item goes for are its price (FinderUtils.GoingOf), so
-- only its cheapest two can leave anything, and the second of them leaves more than the first
-- only where it is of more. A building keeps each item's rival in a list of its own while it
-- reads (NewRivals, Undercut, Rival) and, once what the items go for is settled, takes into the
-- index those that leave more than their item's cheapest (KeepRival): rival (its price),
-- rivalStack, rivalAt. Few items have one, so the index is hardly larger for them. Whenever a
-- row is made the two are set against what the item goes for (Represent).
-- The two exceptions are settled by a pass of their own at a building's end (Finder's
-- IndexBuilder, its rank pass): an item priced by a crowd above three bargains, any of which
-- may leave the most, and gear of several kinds, whose listings are each set against their own
-- level's figure (rivalKind, and rivalGoes where the level is another than the cheapest's).

---@return table rivals a list of rivals with the index's own fields for them: what a building keeps them in while it reads
function FinderUtils.NewRivals()
    -- (And, found in review, 2026-12-06: where in its scan an item's cheapest listing and its
    -- rival each are, their expiry and their seller, kept only of a listing that would be a deal
    -- by the scan's bound: what judging the listing that represents the item in full asks for,
    -- should no deal be held of the item at the building's end. FinderUtils.Spot, RepSale.)
    -- (`more`: the items of which a listing was passed over that neither the cheapest nor the rival is as good as: Undercut, Rival.)
    return { rival = {}, rivalStack = {}, rivalAt = {}, rivalKind = {}, rivalGoes = {}, rivalEnds = {}, loSpot = {}, loExpiry = {}, loSeller = {}, spot = {}, expiry = {}, seller = {}, more = {} }
end

---The rival is no more.
---@param into table the index, or a building's list of rivals
---@param item integer
function FinderUtils.NoRival(into, item)
    into.rival[item], into.rivalStack[item], into.rivalAt[item], into.rivalKind[item], into.rivalGoes[item] = nil, nil, nil, nil, nil
    if into.rivalEnds then
        into.rivalEnds[item] = nil
    end
end

---A listing is about to become the item's cheapest: the cheapest until now is its rival where
---it is of more than the new one, and no listing is where it is not (a dearer one of no more
---leaves no more, whatever the item goes for; and any rival there was is now the third cheapest
---at best).
---@param held table the index; its lo, loStack and loAt are still the old cheapest's
---@param item integer
---@param stack integer the new cheapest's
---@param into table where the rival is kept: a building's list of rivals, or the index itself
function FinderUtils.Undercut(held, item, stack, into)
    local lowest, lowestStack, lowestAt = held.lo[item], held.loStack[item], held.loAt[item]
    if into.more and into.rival[item] and into.rivalStack[item] > stack then
        -- The rival until now is passed over, and it is of more than the new cheapest: where
        -- more than an item's cheapest two lie under its price it may leave the most
        -- (2026-12-06; a building's end reads the item's listings once more for it).
        into.more[item] = true
    end
    FinderUtils.NoRival(into, item)
    if lowest and lowestStack and lowestAt and lowestStack > stack then
        -- (Prices are whole gold: the price for one times the stack, rounded, is the listing's price again.)
        into.rival[item], into.rivalStack[item], into.rivalAt[item] = math.floor(lowest * lowestStack + 0.5), lowestStack, lowestAt
        if into.rivalEnds then
            into.rivalEnds[item] = held.loEnds and held.loEnds[item] or nil     -- its end goes with it (the Market's Age)
        end
    end
    if into.loSpot then
        -- A building's list: where the cheapest until now is goes with it, and where the new
        -- cheapest is is said after this where it would be a deal by the bound (Spot).
        local kept = into.rival[item] ~= nil
        into.spot[item], into.expiry[item], into.seller[item] = kept and into.loSpot[item] or nil, kept and into.loExpiry[item] or nil, kept and into.loSeller[item] or nil
        into.loSpot[item], into.loExpiry[item], into.loSeller[item] = nil, nil, nil
    end
end

---A listing no cheaper than the item's cheapest and of more than it: the rival where there is
---none or it is the cheaper for one.
---@param into table where the rival is kept: a building's list of rivals, or the index itself
---@param item integer
---@param each number its price for one
---@param price integer
---@param stack integer
---@param trader integer
---@param expiry integer|nil when it runs out (kept where `into` keeps rivalEnds: the Market's Age, after 0.33.3)
---@return boolean taken the listing is the rival now
function FinderUtils.Rival(into, item, each, price, stack, trader, expiry)
    local rival = into.rival[item]
    if not rival or each < rival / into.rivalStack[item] then
        if into.more and rival and into.rivalStack[item] > stack then
            into.more[item] = true      -- the rival passed over is of more than this one
        end
        into.rival[item], into.rivalStack[item], into.rivalAt[item], into.rivalKind[item], into.rivalGoes[item] = price, stack, trader, nil, nil
        if into.rivalEnds then
            into.rivalEnds[item] = expiry
        end
        if into.spot then
            into.spot[item], into.expiry[item], into.seller[item] = nil, nil, nil   -- a building's list: where it is is said after this (Spot)
        end
        return true
    elseif into.more and stack > into.rivalStack[item] then
        into.more[item] = true      -- no cheaper than the rival and of more: passed over
    end
    return false
end

---While a building reads the scans: the listing just taken as an item's cheapest or as its rival
---would be a deal by the scan's bound, so where it is is kept with it (found in review,
---2026-12-06). Only such a listing can leave the deal floor against what the item goes for,
---which is no more than the bound; so few items have an entry here.
---@param rivals table the building's list of rivals (NewRivals)
---@param item integer
---@param lowest boolean the listing is the item's cheapest; false: its rival
---@param position integer its item's place in its scan
---@param expiry integer
---@param seller integer
function FinderUtils.Spot(rivals, item, lowest, position, expiry, seller)
    if lowest then
        rivals.loSpot[item], rivals.loExpiry[item], rivals.loSeller[item] = position, expiry, seller
    else
        rivals.spot[item], rivals.expiry[item], rivals.seller[item] = position, expiry, seller
    end
end

---The listing that represents an item (Represent), as Finder keeps a would-be deal, for its
---judging in full at a building's end (found in review, 2026-12-06).
---@param held table the index
---@param item integer
---@param rivals table the building's list of rivals, with where the listings are (Spot)
---@param keepShare number
---@return table|nil sale { its item's place in its scan, stack, price, expiry, seller, trader, margin, kind }; nil where it leaves nothing known, or where it is was not kept: no deal by the bound, or a rival another pass found
---@return number|nil goes what one of it goes for
function FinderUtils.RepSale(held, item, rivals, keepShare)
    local each, stack, trader, margin, price, goes, kind = FinderUtils.Represent(held, item, keepShare)
    if not margin then
        return nil, nil
    end
    local position, expiry, seller
    if held.rival[item] ~= nil and (each ~= held.lo[item] or stack ~= held.loStack[item] or trader ~= held.loAt[item]) then
        -- The rival: the one this building found as it read, and no other.
        if rivals.rival[item] ~= price or rivals.rivalStack[item] ~= stack or rivals.rivalAt[item] ~= trader then
            return nil, nil
        end
        position, expiry, seller = rivals.spot[item], rivals.expiry[item], rivals.seller[item]
    else
        position, expiry, seller = rivals.loSpot[item], rivals.loExpiry[item], rivals.loSeller[item]
    end
    if not position then
        return nil, nil
    end
    return { position, stack, price, expiry, seller, trader, margin, kind }, goes
end

---A building's end: the rival it found of an item is the index's where it leaves something, and
---more than the item's cheapest, against what the item goes for now that that is settled.
---@param held table the index
---@param item integer
---@param from table the building's list of rivals
---@param keepShare number
function FinderUtils.KeepRival(held, item, from, keepShare)
    local goes, rival, stack = held.est[item], from.rival[item], from.rivalStack[item]
    if not goes or not rival then
        return
    end
    local margin = DealsUtils.Margin(rival, stack, goes, keepShare)
    local lowestStack = held.loStack[item]
    local cheapest = lowestStack and DealsUtils.Margin(math.floor(held.lo[item] * lowestStack + 0.5), lowestStack, goes, keepShare) or nil
    if margin > 0 and (not cheapest or margin > cheapest) then
        held.rival[item], held.rivalStack[item], held.rivalAt[item] = rival, stack, from.rivalAt[item]
        if held.rivalEnds then
            held.rivalEnds[item] = from.rivalEnds and from.rivalEnds[item] or nil
        end
    end
end

---The listing that represents an item of the index: its rival where that leaves something and
---more than its cheapest, else its cheapest (so the cheaper for one of two that leave the same,
---and the cheapest where the item goes for nothing known or nothing of it leaves anything).
---What it leaves is a loss as well as a profit (the user, 2026-12-05: "there should always be a
---number there ... it's fine for there to be negative numbers").
---@param held table the index
---@param item integer
---@param keepShare number
---@return number|nil each its price for one
---@return integer|nil stack nil where the cheapest is the one and its place is not known (it may be the one just bought)
---@return integer|nil trader
---@return integer|nil margin what the listing leaves as a whole; nil where what it goes for or its stack is not known
---@return integer|nil price
---@return number|nil goes what one of it goes for: the item's figure, or, for gear, that of the listing's own level
---@return string kind the listing's kind (gear of several kinds is one item)
---@return integer|nil expiry when the listing runs out (the index's loEnds or rivalEnds), whence its age now: the
---Market's Age (after 0.33.3; the user, 2026-12-06, about 21:25: "I think that we should add a column on the market table for age, which shows the age of that listing."); nil where not known
function FinderUtils.Represent(held, item, keepShare)
    local each, stack, goes = held.lo[item], held.loStack[item], held.est[item] or nil
    local price = each and stack and math.floor(each * stack + 0.5) or nil
    local margin = price and goes and DealsUtils.Margin(price, stack, goes, keepShare) or nil
    local rival = held.rival[item]
    if rival then
        local rivalStack, rivalGoes = held.rivalStack[item], held.rivalGoes[item] or goes
        local rivalMargin = rivalGoes and DealsUtils.Margin(rival, rivalStack, rivalGoes, keepShare) or nil
        if rivalMargin and rivalMargin > 0 and (not margin or rivalMargin > margin) then
            return rival / rivalStack, rivalStack, held.rivalAt[item], rivalMargin, rival, rivalGoes, held.rivalKind[item] or held.text[item], held.rivalEnds and held.rivalEnds[item] or nil
        end
    end
    return each, stack, held.loAt[item], margin, price, goes, held.text[item], held.loEnds and held.loEnds[item] or nil
end

---What is kept of one level of gear while its listings are read for the one that leaves the most:
---how many there are, and the listing that leaves the most against the level's price.
---(2026-12-06: a level has its price by the one rule before its listings are read here
---(FinderUtils.PriceOf; the index's Going), and more than its cheapest two may lie under it, as
---for any item. Through part A the cheapest two were kept, and the level's own listings had
---their say here by the third cheapest under its average, FinderUtils.GoingOf.)
---@return table
function FinderUtils.NewLevel()
    return { count = 0 }
end

---One listing of the level. (A listing is kept as Finder keeps a would-be deal: { its item's
---place in its scan, stack, price, expiry, seller, trader, margin, kind }.)
---@param level table FinderUtils.NewLevel's
---@param goes number what the level goes for: its price
---@param keepShare number
---@param position integer its item's place in its scan
---@param stack integer
---@param price integer
---@param expiry integer
---@param seller integer
---@param trader integer
---@param kind string
function FinderUtils.LevelTake(level, goes, keepShare, position, stack, price, expiry, seller, trader, kind)
    level.count = level.count + 1
    local margin = DealsUtils.Margin(price, stack, goes, keepShare)
    local best = level.best
    -- Of two that leave the same, the cheaper for one.
    if margin > 0 and (not best or margin > best[7] or (margin == best[7] and price / stack < best[3] / best[2])) then
        level.best = { position, stack, price, expiry, seller, trader, margin, kind }
    end
end

---The listing of a level that leaves the most against its price; of two that leave the same,
---the cheaper for one.
---@param level table FinderUtils.NewLevel's
---@param goes number the level's price
---@return table|nil listing LevelTake's, its margin in it; nil where none leaves anything
---@return number goes the level's price, as given
function FinderUtils.LevelBest(level, goes)
    return level.best, goes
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
---@param t0 integer|nil the scan's t0 where it is in the packed form (StoreUtils.EachSale; QueryUtils.NextBlock's cursor.t0)
function FinderUtils.MarkMarket(byText, rows, block, items, now, lo, hi, limit, t0)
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
    end, t0)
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
---@param t0 integer|nil the scan's t0 where it is in the packed form (StoreUtils.EachSale; QueryUtils.NextBlock's cursor.t0)
function FinderUtils.AddMarketBlock(byText, byPosition, block, items, traderId, now, t0)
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
    end, t0)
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

---Every listing of one item in one block of a scan in the packed form (the storage rework): a
---listing is 15 bytes that begin with its item's place in the one item list; the place's three
---digits are searched for and taken where a listing begins, so no listing of another item is read.
---@param block string listings of 15 bytes each
---@param digits string the item's place as a listing begins with it (StoreUtils.Digits(place, 3))
---@param t0 integer the scan's start, from which a listing's end is counted in minutes
---@param each fun(stack: integer, price: integer, expiry: integer, seller: integer) seller 0 where the listing names none
function FinderUtils.EachPackedListingOf(block, digits, t0, each)
    local Read = GSL.StoreUtils.ReadDigits
    local at = string.find(block, digits, 1, true)
    while at do
        if (at - 1) % 15 == 0 then
            each(Read(block, at + 3, 2), Read(block, at + 5, 5), t0 + Read(block, at + 10, 3) * 60, Read(block, at + 13, 2))
            at = string.find(block, digits, at + 15, true)
        else
            at = string.find(block, digits, at + 1, true)
        end
    end
end

---Every listing of one item's place in one block of a scan, found by a plain text search for the
---place (no listing of another item is decoded): one item's read (Finder.ReadItem; 2026-12-06,
---part C) costs a search a block, not a walk over every listing kept.
---@param block string listings as "item,stack,price,expiry[,seller];"
---@param item integer the item's position in the scan's item list
---@param each fun(stack: integer, price: integer, expiry: integer, seller: integer) seller 0 where the block names none
function FinderUtils.EachListingOf(block, item, each)
    local head = item .. ","
    local needle = ";" .. head
    local from = 1
    while true do
        local start
        if from == 1 and string.sub(block, 1, #head) == head then
            start = 1
        else
            local found = string.find(block, needle, from == 1 and 1 or from - 1, true)
            if not found then
                return
            end
            start = found + 1
        end
        local stack, price, expiry, seller, stop = string.match(block, "^%d+,(%d+),(%d+),(%d+),?(%d*);()", start)
        if not stop then
            return
        end
        each(tonumber(stack), tonumber(price), tonumber(expiry) + GSL.StoreUtils.EPOCH, tonumber(seller) or 0)
        from = stop
    end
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
---(0.31.0: `went`, what listings of it at other traders probably sold for: the lowest of the three counts.)
---(2026-12-06, part C: `one`, the item's one price { price, how } (Finder.ItemPrice): where it is given,
---every listing is set against that price and nothing else, the view's figure is that price, and a
---price made by "few" marks no listing a deal. The user, 2026-12-06: "Everywhere throughout our
---add-on should definitely be using the same prices". Through part B the view went by the item's
---averages, DealsUtils.Judge, and its own crowd rule, Going: 510 for a resin whose row said 716.)
---@param one table|nil { price: number|nil, how: string|nil }
function FinderUtils.JudgeListed(rows, tsc, guild, guildSales, keepShare, rule, went, one)
    local each, seen, traders, deals = {}, {}, 0, 0
    local floor = DealsUtils.Floor(guildSales, rule)
    if one then
        for _, row in ipairs(rows) do
            if not seen[row.trader] then
                seen[row.trader] = true
                traders = traders + 1
            end
            if row.own then
                row.margin, row.deal = nil, false
            else
                each[#each + 1] = row.price / math.max(1, row.stack)
                row.margin = one.price and DealsUtils.Margin(row.price, row.stack, one.price, keepShare) or nil
                row.deal = row.margin ~= nil and one.how ~= FinderUtils.FEW and row.margin >= floor
                if row.deal then
                    deals = deals + 1
                end
            end
        end
        table.sort(each)
        local median = nil
        if #each > 0 then
            local middle = math.floor((#each + 1) / 2)
            median = (#each % 2 == 1) and each[middle] or (each[middle] + each[middle + 1]) / 2
        end
        local listed = one.how ~= nil and one.how ~= "average"
        return { traders = traders, lo = each[1], median = median, average = one.price, fromListed = listed, listedOver = listed and one.average or nil, fromGuild = false, fromWent = false,
            few = one.how == FinderUtils.FEW, how = one.how, guildSales = guildSales or 0, fast = DealsUtils.Fast(guildSales, rule), deals = deals }
    end
    local average, fromGuild, fromWent = nil, false, false
    for _, row in ipairs(rows) do
        if not seen[row.trader] then
            seen[row.trader] = true
            traders = traders + 1
        end
        local margin, _marginTsc, marginGuild, marginWent = DealsUtils.Judge(row.price, row.stack, tsc, guild, guildSales, keepShare, went)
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
            fromWent = not fromGuild and marginWent ~= nil and margin == marginWent
            average = fromGuild and guild or fromWent and went or tsc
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
    return { traders = traders, lo = each[1], median = median, average = goes or average, fromListed = goes ~= nil, listedOver = goes and average or nil, fromGuild = fromGuild, fromWent = fromWent,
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

-- ("buylist": the Market's rows are the buy list's listings, ShortlistActions' Rows; read by TableActions, never by the
-- index. James, 2026-12-08: "Having a check in the deals/fast sell/scalp filter is perfect".)
FinderUtils.KINDS = { "deal", "fast", "scalp", "buylist" }
FinderUtils.KIND_LABELS = { deal = "Deals", fast = "Fast Sellers", scalp = "Scalp Candidates", buylist = "Buy List" }
FinderUtils.EVERY_KIND_LABEL = "Everything Listed"
-- A scalp candidate. All three are first figures, not measured.
FinderUtils.SCALP_MAX_LISTED = 5        -- listings of it over every scan kept: more cannot all be bought up
FinderUtils.SCALP_MIN_EACH = 10000      -- what one goes for: under it the trouble is not worth it
FinderUtils.SCALP_STALE_DAYS = 14       -- with no sale of it known, a listing up this long says it does not sell
-- What the table is ordered by, column by column (TableUtils.VIEW.trade's columns, in their order).
-- (2026-12-06, part E: the confidence figure, "conf", then N, the representative listing's stack,
-- "stack"; through part D the first was the count of listings, "count", which still orders the rows
-- a press on the name column reads, and there was no N.)
-- (After 0.33.0 the second column is the count of listings again, "count", in N's place: the user,
-- 2026-12-06, after 0.33.0: "Instead of the N column, I kind of miss seeing the number of listings";
-- "stack" was N's order.)
-- (After 0.33.3 "age" before "seen": the Market's Age column, how long its listing has been up, Finder's TRADE_VALUE.age.)
-- (After 0.34.0 "age" after "count": the Market's Age stands after Listings (the user, 2026-12-06, about 23:15: "I want
-- the age column to be right after the listings column.").)
FinderUtils.TRADE_SORTS = { "conf", "count", "age", "lo", "margin", "return", "sales", "seen" }

---Whether an item is one to buy up and set the price of.
---@param count integer its listings over every scan kept
---@param est number|false|nil what one goes for
---@param sold integer|nil the guilds' sales of it in the Days counted
---@param gone integer|nil listings of it seen to go between scans with time left, and bought
---@param soonest integer|nil when its listing nearest its end runs out: the one up the longest
---@param now integer
---@param how string|nil how its price was made (FinderUtils.MadeBy): one made by FinderUtils.FEW makes none
---@return boolean
function FinderUtils.Scalp(count, est, sold, gone, soonest, now, how)
    -- (2026-12-06, the manager's call M1 after part A: a price made by one to four current
    -- listings and no average marks nothing, a scalp candidate no more than a deal or an alert.
    -- Part A had left such an item of 10,000 or more one, which nobody decided.)
    if how == FinderUtils.FEW then
        return false
    end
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

---@param kinds string[] the kinds ticked
---@return string "Everything Listed", the one's label, "Deals + Fast Sellers" (both at once)
function FinderUtils.KindsLabel(kinds)
    -- (A kind has no tick out from 0.32.0: through 0.31.0 this also said "Fast Sellers, not Deals"
    -- and "Everything but Deals". One a list still holds is not said.)
    local ins = FinderUtils.SplitTicks(kinds)
    if #ins == 0 then
        return FinderUtils.EVERY_KIND_LABEL
    end
    local labels = {}
    for index, kind in ipairs(ins) do
        labels[index] = FinderUtils.KIND_LABELS[kind] or kind
    end
    return table.concat(labels, " + ")
end

---What the scans say of an item, as the lines of its tooltip, in the order the user set
---(2026-12-06: "The fair price should be at the very top ... right below the fair price should
---be all lowest price, the seen time for that lowest price, and then the sales lines ... get rid
---of the oldest line ... remove the scalp information, just rename that as lowest ... For
---location, you can remove the prefix, so just show the city: guild name. Listed should be
---renamed as Listings"):
---  Fair Price: 50,000 (150,000)
---  Price: 20,000 x 3
---  Seen: 2 h ago
---  Mournhold
---  Kiosk Kings
---  Listings: 6
---(flowmkt, 2026-12-07: NO CALLER hands `seen` or `where` any more. They left an item's tooltip with the owner's
---words of 2026-12-07 02:40, "on a tooltip, remove scene and the location information for it", and the words
---beside a Market row with his "making sure all the values are correct and the same everywhere" of the same day
---(Finder.TradeDetails has the whole of it). So the lines written today are Fair Price, Low Price, TSC Price,
---Listings. The Seen and place lines below are written only for a caller that hands them, which the checks of
---their form still do; his words of 2026-12-06 about them, quoted here, are superseded for these two surfaces
---and stand for a listing's own words, FinderUtils.Details.)
---The place is two lines of its own, the city and under it the guild's name, with no colon (0.32.0;
---the user, 2026-12-06: "Also, when we're rendering tooltips, the location still takes up 2 lines,
---so I'm thinking just format it with the location on one line and the guild name on the next
---line."); the guild's name alone, one line, where no place is known. Through 0.31.0 it was the
---one line "Mournhold: Kiosk Kings" (his "just show the city: guild name" above, superseded by
---these words for how the place is written; where it sits, right under Seen, stands).
---The price, Seen and the place are one listing's: the one that represents the item in the
---Market, the most profitable (0.32.0; the user, 2026-12-06: "all the rest of the data should
---also be correct, like the trader and the location for the most profitable one rather than the
---lowest price"). Its price for one, then how many it is of where that is more than one, as the
---Market's price cell has them. Through 0.31.0 the line was "Lowest: 20,000" and the three were
---the cheapest listing's (his "all lowest price, the seen time for that lowest price" above,
---superseded by the words of 2026-12-06 for which listing it is; the order of the lines stands).
---The guilds' sales follow (the callers'). The same lines beside a row of the Market and in an
---item's tooltip anywhere else. (Through 0.30.0: Listed, One and All, Oldest, Seen, Fair Price,
---Location. How long the oldest listing has been up and what all of them cost are in no line now.)
---@param row table { count, rep: its representative's price for one, repStack: integer|nil, lo: number|nil the cheapest listing's price for one, loStack: integer|nil, est: number|nil|false } an item of the index
---@param info table { now, where: string[]|nil (ScanUtils.PlaceLines: each a line of its own), seen: integer|nil, fair: number|nil (in place of row.est), stack: integer|nil (how many the tooltip is of), tsc: number|nil (TSC's figure, Tooltip.TscShown: its line under Price, 2026-12-06, part H) }
---@return string[]
function FinderUtils.ItemWords(row, info)
    -- Low Price is the price for one of the item's cheapest current listing, as the index keeps it
    -- (`lo`, `loStack`), its stack after it where it is more than one (gsl-explain, part A; the owner,
    -- 2026-12-06 about 21:35: "Yes, the market row should stay the most profitable listing, where the
    -- tooltip has the low price."). The row's own cells (its price, Profit, %, Seen, the place) stay
    -- the listing that represents it, the most profitable. Where no cheapest is known, the row's
    -- listing as before: through 0.33.3 the line was always that listing's (RepOf).
    local low = row.lo or row.rep
    -- (gsl-ux, 2026-12-08: the line is the Fair Price line's form, the price for one and what the tooltip's stack comes to
    -- at it, TooltipUtils.PriceLine; James, 2026-12-08: "I want those to all use a similar format to the fair price".
    -- Through 0.50.1 the brackets held the cheapest listing's own count, `loStack` or `repStack`, QueryUtils.Stack:
    -- "500 (20)".)
    local fair = info.fair or row.est or nil
    -- The three price lines in the user's order and words: Fair Price, Low Price, TSC Price (the
    -- user, 2026-12-06, after 0.33.0: "On the tooltips, it should be fair price, then it should be
    -- low price, then it should be TSC price."). Low Price is the price for one of the item's
    -- cheapest current listing (above; through 0.33.3 the listing the item's row of the Market shows,
    -- RepOf), its stack after it; the line was headed "Price:" through 0.33.0.
    local lines = {
        GSL.TooltipUtils.FairLine(fair, info.stack),
        GSL.TooltipUtils.PriceLine("Low Price", low, info.stack),
    }
    -- TSC Price Fetcher's figure right under the Low Price line: Fair Price, Low Price, TSC (2026-12-06,
    -- part H; the user's words at TooltipUtils.TscLine: "so it's like fair price, low price, and
    -- then TSC price"). Not where the Fair Price is not known: the ledger leaves TSC's own lines in
    -- such a tooltip (TooltipActions, MarkForTsc), so the line would say it twice.
    -- (Except a figure set aside, said with its mark, Fair Price or not (gsl-pricebits, 2026-12-07): such a
    -- figure alone is no Fair Price now, and the owner, 2026-12-06: "regular users who enter the shops do
    -- unknowingly pay attention to it, so it can be helpful to know what they'd see even if we don't use it
    -- for our own calculations". Where TSC itself runs, its own line stands beside it, unmarked.)
    if info.tsc and (fair or info.tscAside) then
        lines[#lines + 1] = GSL.TooltipUtils.TscLine(info.tsc, info.tscAside, info.stack)
    end
    if info.seen then
        lines[#lines + 1] = "Seen: " .. QueryUtils.Ago(math.max(0, info.now - info.seen))
    end
    for _, line in ipairs(info.where or {}) do
        lines[#lines + 1] = line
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
    return string.format("%s listed  %s  %s", QueryUtils.Number(row.count), row.name, QueryUtils.Gold(row.avg))
end

-- ---------------------------------------------------------------- words

---@param row table
---@return string "250 (200)  Columbine": the price for one and the stack by the one writer (gsl-close, 2026-12-07;
---"200 x Columbine" through 0.40.0, a stack written its own way on the old views' narrow rows)
local function Stack(row)
    return QueryUtils.Stack(QueryUtils.Gold(row.price / math.max(1, row.stack)), row.stack) .. "  " .. row.name
end

---A deal's row: the figure the list is ordered by, then the stack.
---@param mode string a member of DEAL_SORTS
---@param row table
---@return string "+16k  1 x Praxis: Alinor Bed", "+140%  ...", "12,000  ..."
function FinderUtils.DealLabel(mode, row)
    if mode == "return" then
        return "+" .. QueryUtils.Percent(DealsUtils.Return(row.margin, row.price) or 0) .. "  " .. Stack(row)
    elseif mode == "price" then
        return QueryUtils.Gold(row.price) .. "  " .. Stack(row)
    end
    return QueryUtils.SignedGold(row.margin) .. "  " .. Stack(row)
end

---A listing's row: the figure the list is ordered by, then the stack.
---@param mode string a member of LISTING_SORTS
---@param row table
---@return string "342  200 x Columbine", "68,400  200 x Columbine", "200 x Columbine  = 68,400"
function FinderUtils.ListingLabel(mode, row)
    if mode == "priceLow" then
        return QueryUtils.Gold(row.price) .. "  " .. Stack(row)
    elseif mode == "quantity" then
        return Stack(row) .. "  = " .. QueryUtils.Gold(row.price)
    end
    return Stack(row)
end

-- (How long a listing still runs is QueryUtils.Left's, the one writer: FinderUtils.Left went with its one caller,
-- gsl-close, 2026-12-07.)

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
    return QueryUtils.Span(now - newest) .. " to " .. oldText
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
    return string.format("None of the %s listing(s) in %d scan(s) leaves %s gold or more.", QueryUtils.Number(listings), scans, QueryUtils.Number(threshold))
end

---What the screen says beside an item's row on the market list.
---@param row table
---@param info table { traders: { name, lines: string[]|nil (ScanUtils.PlaceLines), count, units, lo }[] cheapest first, scans: integer, tsc: number|nil, salesLines: string[]|nil, bare: boolean|nil no word on the guilds' sales }
---@return string
function FinderUtils.MarketDetails(row, info)
    local lines = {
        string.format("Listed: %s%s at %d of %d trader(s) scanned", Gold(QueryUtils.Number(row.count)), row.units ~= row.count and string.format(" (%s in all)", QueryUtils.Number(row.units)) or "",
            row.traders, info.scans),
    }
    if row.hi and row.lo and row.hi > row.lo then
        lines[#lines + 1] = string.format("For one: avg %s, %s - %s", Gold(QueryUtils.Gold(row.avg)), QueryUtils.Gold(row.lo), QueryUtils.Gold(row.hi))
    else
        lines[#lines + 1] = "For one: " .. Gold(QueryUtils.Gold(row.avg))
    end
    -- TSC Price Fetcher's figure under the line of prices (2026-12-06, part H: this old view has no
    -- Price line; TooltipUtils.TscLine has the user's words). Through part G a "TSC avg" line at the
    -- foot of the traders, which would now say it twice.
    lines[#lines + 1] = GSL.TooltipUtils.TscLine(info.tsc, info.tscAside)
    for index, trader in ipairs(info.traders) do
        if index > FinderUtils.MAX_TRADER_LINES then
            lines[#lines + 1] = string.format("and %d more trader(s)", #info.traders - FinderUtils.MAX_TRADER_LINES)
            break
        end
        -- A trader's place is a line of its own, and its guild with what it lists the line under
        -- it (0.32.0, as an item's lines name a trader: ScanUtils.PlaceLines; the user, 2026-12-06:
        -- "format it with the location on one line and the guild name on the next line"). Through
        -- 0.31.0 the one line "Mournhold - Kiosk Kings: 2 from 90,000" (trader.name, a list's label).
        local named = trader.lines or { trader.name }
        for at = 1, #named - 1 do
            lines[#lines + 1] = named[at]
        end
        lines[#lines + 1] = string.format("%s: %s %s %s", named[#named], QueryUtils.Number(trader.count), trader.count > 1 and "from" or "at", Gold(QueryUtils.Gold(trader.lo)))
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
    -- (flowmkt's review, 2026-12-07: the Fair Price line and the profit under it are ONE figure. A row that was
    -- judged says the figure it was judged by: a Listings row its `fair` (TableUtils.JudgeListings: a level of
    -- gear has its level's), a row of a deals reading its `average` (the figure its margin was worked from). Only
    -- a row nothing judged takes the item's figure the caller hands, and its profit is worked from that. Through
    -- 0.39.0 the line was always the caller's figure, beside a margin that could be of another.)
    local lines = {}
    local fair = row.margin ~= nil and (row.fair or row.average) or nil
    fair = fair or info.fair
    if fair then
        lines[1] = GSL.TooltipUtils.FairLine(fair, row.stack)
    end
    -- (Its gold by the one formatter of gold, QueryUtils.Gold, 2026-12-06, part D; counts as they were.)
    lines[#lines + 1] = "Price: " .. Gold(QueryUtils.Gold(row.price))
    if row.stack > 1 then
        lines[#lines + 1] = "For one: " .. QueryUtils.Stack(Gold(QueryUtils.Gold(row.price / row.stack)), row.stack)     -- (gsl-close, 2026-12-07: the one writer of a stack; "For one: 250, stack of 200" through 0.40.0)
    end
    -- TSC Price Fetcher's figure under the Price line (2026-12-06, part H; TooltipUtils.TscLine has
    -- the user's words), after the price for one where the listing is a stack, since TSC's figure
    -- is for one: "Price: 40K, TSC Price: 10K" would read as a bargain (headed "TSC Price:" from part E). Through part G a "TSC avg" line
    -- under the listing's age, which would now say it twice; the margin "Resell at TSC avg" stays.
    lines[#lines + 1] = GSL.TooltipUtils.TscLine(info.tsc, info.tscAside, row.stack)
    -- Where it is, as an item's lines say it: the place, and under it the guild, each a line of
    -- its own (0.32.0; the user, 2026-12-06: "Also, when we're rendering tooltips, the location
    -- still takes up 2 lines, so I'm thinking just format it with the location on one line and
    -- the guild name on the next line."; one line, "Mournhold: Kiosk Kings", through 0.31.0).
    for _, line in ipairs(GSL.ScanUtils.PlaceLines(tostring(info.traderName), info.traderWhere)) do
        lines[#lines + 1] = line
    end
    if info.mine then
        lines[#lines + 1] = "Your listing"
    elseif info.sellerName then
        lines[#lines + 1] = "Seller: " .. tostring(info.sellerName)
    end
    lines[#lines + 1] = string.format("Scanned %s, %s", QueryUtils.Ago(now - (info.scannedAt or now)), QueryUtils.Left(row.expiry - now))      -- (gsl-close, 2026-12-07: the one writer of time left; under a minute read "0 min left" through 0.40.0)
    -- A listing runs 30 days: what is left of it says how long it has been up.
    lines[#lines + 1] = "Listed " .. QueryUtils.Ago(math.max(0, now - FinderUtils.ListedAt(row.expiry)))
    if info.guild then
        lines[#lines + 1] = string.format("Guild avg: %s (%s %s)", Gold(QueryUtils.Gold(info.guild)), QueryUtils.Number(info.guildSales or 0), info.guildSales == 1 and "sale" or "sales")
    end
    -- (No line of what the listing would bring sold on, gsl-ux2; James, 2026-12-08 about 02:20, of that line on a
    -- trader's tooltip: "that doesn't need to be there at all. The user can see the price in the table, so it's kind of
    -- irrelevant. I don't know if that same tooltip is shown in other views, but my hunch is that that information
    -- probably is not needed." The row's Profit and % cells say it. Through 0.51.0 "Resell at Fair Price: +576 net" stood
    -- here, the row's margin, in the deals' gold where the row was a deal; flowmkt, 2026-12-07, made it the row's own.)
    -- A deal knows the other listings of its item over every scan (FinderUtils.SetAgainstOthers).
    if row.others then
        if row.others == 0 then
            lines[#lines + 1] = "No other listing of it in the scans."
        else
            lines[#lines + 1] = string.format("%s other listing(s) of it in the scans, from %s%s", QueryUtils.Number(row.others), Gold(QueryUtils.Gold(row.otherLow or 0)),
                row.othersUnder > 0 and string.format("; %s under the average", QueryUtils.Number(row.othersUnder)) or "")
        end
        -- (Through 0.51.0, for a deal judged by what its listings ask: "Goes for what its listings ask, 40K: +16.8K net";
        -- gone with the profit line above, gsl-ux2.)
    end
    if info.salesLines and #info.salesLines > 0 then
        lines[#lines + 1] = ""
        for _, line in ipairs(info.salesLines) do
            lines[#lines + 1] = line
        end
    end
    return table.concat(lines, "\n")
end

-- ---------------------------------------------------------------- the bound on judgings
--
-- A judging in full is questions to the game, so a building of the index judges so many at the
-- most (MAX_JUDGED, FinderActions) in each of its two passes: the would-be deals the averages
-- pick, as the scans are read; and the late ones, once every item's price is final (a rival
-- that leaves more than the cheapest, the deal mark of an item its listings priced above its
-- average, a listing that represents an item with no deal held). Each pass takes its best
-- first, and what a pass leaves unjudged is marked (`why`, below) and counted, said in the log
-- and on the Market. (gsl-miss, 2026-12-06. Through 0.33.6 the late pass judged only while the
-- first had left some of the one count: at the owner's 14,016 items and his floor of 5,000 the
-- first spent all 1,500, and none of the late ones was judged nor counted. His Recipe:
-- Bewitched Sugar Skulls at 40,000 against a Fair Price of 65,000 was one: gold at the trader,
-- white in the Market and out of its Deals tick. The owner, 2026-12-06 about 21:12, of such a
-- one: "I visited the trader. The bar is gold. It is a deal, so I did buy it, but for some
-- reason, the table didn't show it.")
--
-- Why the index holds no deal of an item, where it names a reason (`built.why[item]`; the
-- item's account reads it, and test/market_miss.lua sets it against a trader's results):
FinderUtils.WHY_UNJUDGED = "unjudged"   -- a would-be deal the bound left unjudged
FinderUtils.WHY_CHEAPER = "cheaper"     -- judged a deal, then no deal against the price its cheaper listings made (Going)
FinderUtils.WHY_FEW = "few"             -- a price listings alone made marks nothing: any number of listings with no average and fewer than MIN_SOLD known sales (gsl-writconf)
FinderUtils.WHY_WAIT = "wait"           -- a would-be deal whose judging waits for a view that shows its row (the lean-memory plan, P2; `wait[item]`)

---A pass's judgings, queued: the best first, by what each listing leaves (its sale's [7]), then by item.
---@param due table[] { item, sale, ... }
function FinderUtils.SortDue(due)
    table.sort(due, function(a, b)
        if a[2][7] ~= b[2][7] then
            return a[2][7] > b[2][7]
        end
        return a[1] < b[1]
    end)
end

---The would-be deals a pass left unjudged, from `from` on: each marked, where no deal is held of it.
---@param built table the index
---@param list table items, or entries whose [1] is the item
---@param from integer
---@return integer marked
function FinderUtils.LeftUnjudged(built, list, from)
    local marked = 0
    for index = from, #list do
        local entry = list[index]
        local item = type(entry) == "table" and entry[1] or entry
        if not built.deal[item] then
            built.why[item] = FinderUtils.WHY_UNJUDGED
            marked = marked + 1
        end
    end
    return marked
end

---Whether an item's judging as a deal is yet to be made: it waits for a view that shows its row
---(the lean-memory plan, P2: `wait[item]`), or the bound on judgings left it (`why[item]`
---unjudged). Both are let through the Deals tick as the would-be deals they are, counted on the
---reading's summary as one figure (`summary.unjudged`, one count and one meaning) and judged where a
---reading shows their row (Finder.Trade). Through 0.33.7 an item the bound left was named on a line
---of its own and judged by no view; the merge of 0.33.7 into the lean-memory work made them one.
---@param held table the index
---@param item integer
---@return boolean
function FinderUtils.Unjudged(held, item)
    return (held.wait ~= nil and held.wait[item] ~= nil) or (held.why ~= nil and held.why[item] == FinderUtils.WHY_UNJUDGED)
end

---@param why table<integer, string> the index's reasons
---@return integer how many items the bound left unjudged
function FinderUtils.CountUnjudged(why)
    local n = 0
    for _, reason in pairs(why) do
        if reason == FinderUtils.WHY_UNJUDGED then
            n = n + 1
        end
    end
    return n
end

GSL.FinderUtils = FinderUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("FinderUtils")
end
