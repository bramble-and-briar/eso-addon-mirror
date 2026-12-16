-- Item prices through LibPrice.
--
-- Market sources only: asked with no source list, LibPrice falls back to the NPC *sell* value when
-- no market data exists, which would make every unknown item look nearly free. An NPC *purchase*
-- price (what a merchant charges, from Master Merchant's vendor table via LibPrice) is used when it
-- is lower than the market price. A user override beats both.
--
-- Source order, the priceOrder setting: Tamriel Trade Centre, then Arkadius Trade Tools, then Master
-- Merchant by default (MM is often off for alchemy items while TTC has plenty of data for them, the
-- player's experience); "mm" is LibPrice's own order, MM, ATT, TTC. LibPrice ignores the order of
-- the sources it is given and always tries MM, ATT, TTC, so each source is asked on its own.

local NS = TrainerCore_Target
NS.Prices = NS.Prices or {}
local Prices = NS.Prices
local Core = NS.Core

local CACHE_SECONDS = 300
local cache = {}

function Prices.HasLibPrice()
    return LibPrice ~= nil and LibPrice.ItemLinkToPriceGold ~= nil
end

Prices.ORDERS = { ttc = { "ttc", "att", "mm" }, mm = { "mm", "att", "ttc" } }
local SOURCE_NAMES = { ttc = "Tamriel Trade Centre", att = "Arkadius Trade Tools", mm = "Master Merchant" }
local SOURCE_ADDONS = { ttc = "TamrielTradeCentre", att = "ArkadiusTradeTools", mm = "MasterMerchant" }

function Prices.SourceOrder()
    return Prices.ORDERS[NS.settings and NS.settings.priceOrder] or Prices.ORDERS.ttc
end

local function market(link)
    if not Prices.HasLibPrice() then return nil end
    for _, source in ipairs(Prices.SourceOrder()) do
        local ok, gold = pcall(LibPrice.ItemLinkToPriceGold, link, source)
        if ok and type(gold) == "number" and gold > 0 then return gold, source end
    end
    return nil
end

local function npcPurchase(link)
    if not (LibPrice and LibPrice.NPCPrice) then return nil end
    local ok, npc = pcall(LibPrice.NPCPrice, link)
    if ok and type(npc) == "table" and type(npc.npcPurchase) == "number" and npc.npcPurchase > 0 then
        return npc.npcPurchase
    end
    return nil
end

-- Returns price, source ("override" | "mm" | "att" | "ttc" | "npc") or nil.
function Prices.Get(itemId)
    local overrides = NS.settings and NS.settings.priceOverrides
    if overrides and overrides[itemId] then return overrides[itemId], "override" end

    local now = Core.Now()
    local hit = cache[itemId]
    if hit and now - hit.t < CACHE_SECONDS then return hit.price, hit.source end

    local link = Core.ItemLink(itemId)
    local price, source = market(link)
    local npc = npcPurchase(link)
    if npc and (not price or npc < price) then price, source = npc, "npc" end
    cache[itemId] = { price = price, source = source, t = now }
    return price, source
end

-- NPC purchase price only (what a merchant would charge), or nil.
function Prices.NpcPurchase(itemId)
    return npcPurchase(Core.ItemLink(itemId))
end

function Prices.ClearCache()
    cache = {}
end

-- Which LibPrice market sources currently answer, for the pre-flight report.
function Prices.SourcesText()
    if not Prices.HasLibPrice() then return "LibPrice is not loaded: no market prices" end
    local names = {}
    for _, source in ipairs(Prices.SourceOrder()) do
        if _G[SOURCE_ADDONS[source]] then names[#names + 1] = SOURCE_NAMES[source] end
    end
    if #names == 0 then return "LibPrice found no price addon (TTC, ATT or Master Merchant)" end
    return "prices from " .. table.concat(names, ", then ")
end
