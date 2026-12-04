-- AlchemySurveyRerollerValueActions.lua: what a set of nodes is worth, and what was looted
--
-- Price: TSC Price Fetcher's average sale price (TSCPriceDataAPI:GetPrice(itemLink)), if that add-on is loaded.
-- Without it nothing here has a price and the gold line stays hidden.
-- Item: a node gives the item of its own name (a Columbine node gives Columbine). The link of each reagent is made
--   from its item id and kept only if the game gives that link the node's name; any other node's link is learned
--   the first time its item is looted at a site (SavedVars `links`).
-- Yield: how many items one node gives. Learned from the loot at survey sites, per node name (SavedVars `yields`):
--   the average, least and most over the nodes harvested. Until three nodes of a name are harvested a reagent uses
--   all reagents together, and until three of those: 6 to 12, 9 on average (a survey plant is said to give 6, or
--   12 when Plentiful Harvest doubles it).
-- Estimate of a set = for each named node: price x yield. The range is the least and the most the nodes may give
--   at that price.
local Value = {}

local NodeUtils = AlchemySurveyReroller.NodeUtils
local LogUtils = AlchemySurveyReroller.LogUtils

Value.SEED = { avg = 9, min = 6, max = 12 }
Value.LEARNED_N = 3            -- a yield is trusted from this many nodes on
Value.MERGE_MS = 1000          -- loot of one item this close together came from one node
local MERGE_MS = Value.MERGE_MS

-- reagent item ids (the plants, mushrooms and water plants)
local REAGENT_IDS = { 30148, 30149, 30151, 30152, 30153, 30154, 30155, 30156, 30157, 30158, 30159, 30160, 30161, 30162, 30163, 30164, 30165, 30166, 77590, 77591 }

Value.links = {}               -- node key -> item link
local pooled = { n = 0, sum = 0 }   -- every reagent's yield together
local pending                   -- { key, qty, ms }: the node being looted right now
local seeded = false

local function SV() return AlchemySurveyReroller.state.savedVars end

---@return string|nil key the item's name in lower case (a node's key, for the item a node gives), string|nil name
local function ItemName(link)
    local name = zo_strformat("<<1>>", GetItemLinkName(link) or "")
    if name == "" then return nil, nil end
    return string.lower(name), name
end

---Make the reagents' links from their ids; a link counts only under the name the game gives it.
local function Seed()
    seeded = true
    for _, id in ipairs(REAGENT_IDS) do
        local link = string.format("|H1:item:%d:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", id)
        local key = ItemName(link)
        if key and NodeUtils.IsReagent(key) then Value.links[key] = link end
    end
    for key, link in pairs(SV().links) do Value.links[key] = link end
    pooled.n, pooled.sum, pooled.min, pooled.max = 0, 0, nil, nil
    for key, y in pairs(SV().yields) do
        if NodeUtils.IsReagent(key) then
            pooled.n, pooled.sum = pooled.n + y.n, pooled.sum + y.sum
            if not pooled.min or y.min < pooled.min then pooled.min = y.min end
            if not pooled.max or y.max > pooled.max then pooled.max = y.max end
        end
    end
end

---@return table|nil TSC Price Fetcher's API
local function Api()
    local api = _G["TSCPriceDataAPI"]
    if type(api) == "table" and type(api.GetPrice) == "function" then return api end
    return nil
end

---Is there a price source?
function Value.Available()
    return Api() ~= nil
end

---@param link string
---@return number|nil price of one, boolean loading the price list is still being read
function Value.PriceOfLink(link)
    local api = Api()
    if not api then return nil, false end
    local ok, price = pcall(api.GetPrice, api, link)
    if not ok then return nil, false end
    if type(price) == "number" and price > 0 then return price, false end
    return nil, price ~= nil and price == api.LOADING
end

---@param key string node key
---@return number|nil price of one item the node gives, boolean loading
function Value.Price(key)
    if not seeded then Seed() end
    local link = Value.links[key]
    if not link then return nil, false end
    return Value.PriceOfLink(link)
end

---@param key string node key
---@return number|nil avg, number|nil min, number|nil max items one node gives; nil when nothing is known
function Value.Yield(key)
    if not seeded then Seed() end
    local y = SV().yields[key]
    if y and y.n >= Value.LEARNED_N then return y.sum / y.n, y.min, y.max end
    if NodeUtils.IsReagent(key) then
        if pooled.n >= Value.LEARNED_N then return pooled.sum / pooled.n, pooled.min, pooled.max end
        return Value.SEED.avg, Value.SEED.min, Value.SEED.max
    end
    if y and y.n > 0 then return y.sum / y.n, y.min, y.max end
    return nil, nil, nil
end

---What the nodes counted in `counts` are worth.
---@param counts table<string, integer> node key -> how many
---@param less table<string, integer>|nil node key -> how many of them to leave out (their loot is already in the bag)
---@return number avg, number min, number max, integer priced nodes with a price, integer unpriced, boolean loading
function Value.Estimate(counts, less)
    local avg, lo, hi, priced, unpriced, loading = 0, 0, 0, 0, 0, false
    for key, n in pairs(counts) do
        local price, isLoading = Value.Price(key)
        local yAvg, yMin, yMax = Value.Yield(key)
        if less and less[key] then n = n - less[key] end
        if n <= 0 then
            -- every node of this name is already looted
        elseif price and yAvg then
            avg, lo, hi, priced = avg + n * price * yAvg, lo + n * price * yMin, hi + n * price * yMax, priced + n
        else
            unpriced = unpriced + n
            loading = loading or isLoading
        end
    end
    return avg, lo, hi, priced, unpriced, loading
end

local function Commit()
    local p = pending
    if not p then return end
    pending = nil
    local yields = SV().yields
    local y = yields[p.key]
    if not y then y = { n = 0, sum = 0, min = p.qty, max = p.qty }; yields[p.key] = y end
    y.n, y.sum = y.n + 1, y.sum + p.qty
    if p.qty < y.min then y.min = p.qty end
    if p.qty > y.max then y.max = p.qty end
    if NodeUtils.IsReagent(p.key) then
        pooled.n, pooled.sum = pooled.n + 1, pooled.sum + p.qty
        if not pooled.min or p.qty < pooled.min then pooled.min = p.qty end
        if not pooled.max or p.qty > pooled.max then pooled.max = p.qty end
    end
    LogUtils.Event("yield: one %s node gave %d (now %d node(s): %.1f on average, %d to %d)", NodeUtils.Display(p.key), p.qty, y.n, y.sum / y.n, y.min, y.max)
end

---Close the node being looted once nothing more came from it: its yield is learned. Call every tick.
function Value.Settle(now)
    if pending and now - pending.ms >= MERGE_MS then Commit() end
end

---Close it now.
function Value.Flush()
    Commit()
end

---A fresh tally of loot.
---@return table
function Value.NewLoot()
    return { items = {}, order = {}, count = 0, gold = 0, unpriced = 0 }
end

---Loot received at a survey site.
---@param loot table from Value.NewLoot
---@param link string item link
---@param quantity integer
---@param nodeKeys table<string, any> the node names of the set being harvested: loot of that name is a node's yield
---@return string|nil key the item's name as a node key
function Value.AddLoot(loot, link, quantity, nodeKeys, now)
    if not seeded then Seed() end
    local key, name = ItemName(link)
    if not key then return nil end
    local price = Value.PriceOfLink(link)
    local item = loot.items[key]
    if not item then
        item = { key = key, name = name, qty = 0, gold = 0, price = price }
        loot.items[key] = item
        loot.order[#loot.order + 1] = key
    end
    item.qty = item.qty + quantity
    loot.count = loot.count + quantity
    if price then
        item.price = price
        item.gold = item.gold + price * quantity
        loot.gold = loot.gold + price * quantity
    else
        loot.unpriced = loot.unpriced + quantity
    end
    if nodeKeys[key] then
        if Value.links[key] ~= link then Value.links[key] = link; SV().links[key] = link end
        if pending and pending.key == key and now - pending.ms < MERGE_MS then
            pending.qty, pending.ms = pending.qty + quantity, now
        else
            Commit()
            pending = { key = key, qty = quantity, ms = now }
        end
    end
    LogUtils.Event("loot: %d x %s%s", quantity, name, price and string.format(" @ %d = %d gold", price, price * quantity) or " (no price)")
    return key
end

---The loot in words, most valuable first: "36 Columbine, 12 Bugloss".
---@return string
function Value.LootText(loot)
    local order = {}
    for i, key in ipairs(loot.order) do order[i] = key end
    table.sort(order, function(a, b)
        local ia, ib = loot.items[a], loot.items[b]
        if ia.gold ~= ib.gold then return ia.gold > ib.gold end
        return a < b
    end)
    local parts = {}
    for i, key in ipairs(order) do parts[i] = loot.items[key].qty .. " " .. loot.items[key].name end
    return table.concat(parts, ", ")
end

---Forget every yield learned.
function Value.ForgetYields()
    local yields = SV().yields
    for key in pairs(yields) do yields[key] = nil end
    pending = nil
    Seed()
end

AlchemySurveyReroller.Value = Value
