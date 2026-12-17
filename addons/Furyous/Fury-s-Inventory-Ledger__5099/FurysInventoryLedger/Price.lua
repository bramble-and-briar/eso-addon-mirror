-- Fury's Inventory Ledger - market value (2026.12.16.01)
-- What your items would sell for to other players, for the Summary and the inventory window.
-- Prices come from a price addon the player already has: with LibPrice, from Tamriel Trade
-- Centre, Master Merchant or Arkadius' Trade Tools (the one picked in settings); without
-- LibPrice, from Tamriel Trade Centre on its own. Tamriel Trade Centre gives its sale average,
-- or its suggested price for an item with no recent sales. The other two give their average
-- sale price. Only unbound items that are not stolen count, and guild bank items never do.
--
-- Off means off: nothing here looks up a price until Market value is turned on and the Summary
-- or the inventory window asks. Prices are looked up one item per step through LibAsync, only
-- when it is calm (FIL.Calm: no fight, no crafting station, no item change in the last two
-- seconds), and kept for the session. Nothing new is saved except the day's total.

local FIL = FurysInventoryLedger

local P = {}
FIL.Price = P

local OLD_AFTER_S  = 2 * 86400   -- Albert: "more than a couple days old" says so
local NOT_CALM_MS  = 1000        -- not calm, or the price addon not ready yet: look again this much later

-- The sources, in the order the settings list them. `name` is what the player reads.
local SOURCES = {
    { key = "ttc", name = "Tamriel Trade Centre" },
    { key = "mm",  name = "Master Merchant" },
    { key = "att", name = "Arkadius' Trade Tools" },
}
local NAMES = {}
for _, s in ipairs(SOURCES) do NAMES[s.key] = s.name end

------------------------------------------------------------------------------
-- Which sources this player has
------------------------------------------------------------------------------
-- All three are optional add-ons (OptionalDependsOn), so each one is looked for.
local function Has(key)
    if key == "ttc" then return TamrielTradeCentrePrice ~= nil end
    if LibPrice == nil then return false end
    if key == "mm" then return MasterMerchant ~= nil end
    if key == "att" then return ArkadiusTradeTools ~= nil end
    return false
end

-- Each source's own sign that its prices have loaded.
local function Ready(key)
    if key == "ttc" then return true end   -- loaded with the add-on; no price table = no prices
    if key == "mm" then return MasterMerchant.isInitialized == true end
    if key == "att" then return LibPrice.CanATTPrice() == true end
    return false
end

-- The sources installed, for the settings drop-down: { names }, { keys }.
function P.Choices()
    local names, keys = {}, {}
    for _, s in ipairs(SOURCES) do
        if Has(s.key) then
            names[#names + 1] = s.name
            keys[#keys + 1] = s.key
        end
    end
    return names, keys
end

function P.On()
    return FIL.GetSettings().market == true
end

-- The source in use: the one picked in settings while it is installed, else the first installed.
-- nil when there is none.
function P.Source()
    local picked = FIL.GetSettings().marketSource
    if picked and Has(picked) then return picked end
    for _, s in ipairs(SOURCES) do
        if Has(s.key) then return s.key end
    end
    return nil
end

function P.SourceName()
    local key = P.Source()
    return key and NAMES[key] or ""
end

-- How the price is worked out, in a few words.
function P.HowText()
    local key = P.Source()
    if key == "ttc" then
        return "Tamriel Trade Centre sale average, or its suggested price for items with no recent sales"
    end
    if key then return P.SourceName() .. " average sale price" end
    return ""
end

-- Shown when Market value is on but no price addon is there.
P.NEED_TEXT = "Market value needs Tamriel Trade Centre, or LibPrice with Master Merchant or Arkadius' Trade Tools."

------------------------------------------------------------------------------
-- How old the prices are
------------------------------------------------------------------------------
-- Only Tamriel Trade Centre prices come from a download. Master Merchant and Arkadius' Trade
-- Tools count your guilds' sales as they happen, so they are never "out of date" here.
-- Answers the age in seconds, or nil.
function P.Age()
    if P.Source() ~= "ttc" then return nil end
    local prices = TamrielTradeCentrePrice.PriceTable
    local stamp = prices and prices.TimeStamp
    if type(stamp) ~= "number" then return nil end
    return GetTimeStamp() - stamp
end

function P.IsOld()
    local age = P.Age()
    return age ~= nil and age > OLD_AFTER_S
end

function P.AgeDays()
    local age = P.Age()
    return age and zo_floor(age / 86400) or 0
end

-- The warning line, or nil while the prices are fresh.
function P.OldText()
    if not P.IsOld() then return nil end
    return zo_strformat("Prices are out of date: Tamriel Trade Centre prices were downloaded <<1>> days ago. Run the TTC Client to update them.",
        P.AgeDays())
end

------------------------------------------------------------------------------
-- What counts
------------------------------------------------------------------------------
-- A saved stack that can be sold to other players: an item (not a currency, not furniture
-- known by name only), not bound, not stolen.
function P.Sellable(it)
    return it.l ~= nil and not it.cur and not it.b and not it.s
end

------------------------------------------------------------------------------
-- Prices, kept for the session
------------------------------------------------------------------------------
local cache = {}          -- link -> gold each (number), or false when the source has no price
local cacheSource         -- the source the cache was filled from
local queue, queued, at = {}, {}, 1
local waiters = {}        -- name -> function, called once the queue is done
local running = false
local task = LibAsync:Create(FIL.name .. "Prices")

-- Another source picked (or the one in use removed): every price is looked up again.
local function CheckSource()
    local key = P.Source()
    if key == cacheSource then return end
    task:Cancel()
    running = false
    cache, queue, queued, at = {}, {}, {}, 1
    cacheSource = key
end

-- One price straight from the source. false when it has none.
local function LookUp(key, link)
    local data
    if LibPrice ~= nil then
        data = LibPrice.Price(key, link)
    elseif key == "ttc" then
        data = TamrielTradeCentrePrice:GetPriceInfo(link)
    end
    if not data then return false end
    local gold
    if key == "ttc" then
        gold = data.SaleAvg or data.SuggestedPrice   -- Albert: the sale average first
    else
        gold = data.avgPrice
    end
    if type(gold) ~= "number" or gold <= 0 then return false end
    return gold
end

-- The price of one item: gold each, false (no price), or nil (not looked up yet: call Want).
-- 2026.12.16.03: call P.Begin once before a round of Get/Want/Worth (it was checked on every item).
function P.Get(link)
    return cache[link]
end

-- Notes an item whose price is still to look up.
function P.Want(link)
    if cache[link] ~= nil or queued[link] then return end
    queued[link] = true
    queue[#queue + 1] = link
end

-- Gold for a number of one item, rounded. nil while the price is not known yet.
function P.Worth(link, qty)
    local each = cache[link]
    if each == nil then return nil end
    if not each then return 0 end
    return zo_floor(each * qty + 0.5)
end

-- Answers true while it wants to be called again (LibAsync's rule for a task function).
local function Step(t)
    if not cacheSource then
        running = false
        return false
    end
    if not FIL.Calm() or not Ready(cacheSource) then
        t:Delay(NOT_CALM_MS, Step)
        return false
    end
    local link = queue[at]
    if link then
        at = at + 1
        queued[link] = nil
        if cache[link] == nil then cache[link] = LookUp(cacheSource, link) end
        return true
    end
    -- done: the windows that asked draw again, a moment later and outside this task
    queue, at = {}, 1
    running = false
    local done = waiters
    waiters = {}
    for _, fn in pairs(done) do zo_callLater(function() fn() end, 10) end
    return false
end

-- Call once before a round of Get, Want and Worth: makes sure the prices are from the source in use.
function P.Begin()
    CheckSource()
end

-- Looks up every price noted with Want, in steps, then calls fn. `name` keeps one fn per window.
function P.Warm(name, fn)
    CheckSource()
    waiters[name] = fn
    if running then return end
    running = true
    task:Call(Step)
end

-- Market value turned off: stop, and let the cache go.
function P.Stop()
    task:Cancel()
    running = false
    cache, queue, queued, at, waiters = {}, {}, {}, 1, {}
    cacheSource = nil
end

-- A Market value setting changed: the open windows draw again.
function FIL.MarketChanged()
    if SCENE_MANAGER:IsShowing(FIL.SUMMARY_SCENE) then FIL.RefreshSummary() end
    FIL.RefreshBrowser()   -- does nothing while the window is closed
end
