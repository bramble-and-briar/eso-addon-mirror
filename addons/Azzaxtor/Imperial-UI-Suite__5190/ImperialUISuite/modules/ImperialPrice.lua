-- ImperialPrice (deo Imperial UI Suite)
if ImperialUI.Use("ImperialPrice") then
-- Imperial Price
-- Kad stavis predmet na prodaju u guild trader-u, addon sam upise cenu iz
-- Tamriel Trade Centre (TTC) podataka: "zlatnu sredinu" – ni previse ni premalo.
--
-- Zlatna sredina:
--   * ako TTC ima i predlog cene i prosek stvarnih prodaja -> sredina izmedju njih
--   * inace sredina izmedju TTC predloga i proseka oglasa
--   * inace samo TTC predlog, ili prosek oglasa
--   * uvek izmedju najnize i najvise cene sa trzista
--   * zaokruzeno na "lepu" cenu (npr. 12,350 umesto 12,347)

ImperialPrice = ImperialPrice or {}
local IP = ImperialPrice
IP.name = "ImperialPrice"

local EM = EVENT_MANAGER

local defaults = {
    enabled = true,
    adjust  = 0,      -- procenat: npr. -5 = 5% jeftinije od zlatne sredine
    chat    = true,   -- jedan red u chatu sa cenom kad stavis predmet na prodaju
    tooltip = true,   -- red "Imperial cena" u opisu predmeta
}

local function Print(msg)
    d("|cC9A55A[Imperial Price]|r " .. msg)
end

local function Gold(n)
    return ZO_CommaDelimitNumber(math.floor(n + 0.5))
end

------------------------------------------------------------
-- Citanje cena iz TTC addona
------------------------------------------------------------
local function GetTTCInfo(itemLink)
    local ttc = TamrielTradeCentrePrice
    if not ttc or not ttc.GetPriceInfo then return nil end
    local ok, info = pcall(ttc.GetPriceInfo, ttc, itemLink)
    if not ok or type(info) ~= "table" then return nil end
    return info
end

local function Num(v)
    v = tonumber(v)
    if v and v > 0 then return v end
    return nil
end

-- "lepa" cena
local function NiceRound(p)
    if p < 100 then return math.max(1, math.floor(p + 0.5)) end
    local step
    if p < 1000 then step = 5
    elseif p < 10000 then step = 10
    elseif p < 100000 then step = 50
    else step = 100 end
    return math.floor(p / step + 0.5) * step
end

-- vraca cenu po komadu i opis odakle je
function IP.GoldenPrice(itemLink)
    local info = GetTTCInfo(itemLink)
    if not info then return nil end

    local suggested = Num(info.SuggestedPrice)
    local listAvg   = Num(info.Avg)
    local saleAvg   = Num(info.SaleAvg)
    local minP      = Num(info.Min)
    local maxP      = Num(info.Max)

    local price, how
    if suggested and saleAvg then
        price, how = (suggested + saleAvg) / 2, "middle of TTC suggestion and sales average"
    elseif suggested and listAvg then
        price, how = (suggested + listAvg) / 2, "middle of TTC suggestion and listing average"
    elseif suggested then
        price, how = suggested, "TTC suggestion"
    elseif saleAvg then
        price, how = saleAvg, "sales average"
    elseif listAvg then
        price, how = listAvg, "listing average"
    else
        return nil
    end

    if minP and price < minP then price = minP end
    if maxP and price > maxP then price = maxP end

    if IP.sv.adjust ~= 0 then
        price = price * (1 + IP.sv.adjust / 100)
    end
    return price, how, info
end

------------------------------------------------------------
-- Upis cene kad stavis predmet na prodaju
------------------------------------------------------------
local function SetPrice(total)
    if TRADING_HOUSE and TRADING_HOUSE.SetPendingPostPrice then
        TRADING_HOUSE:SetPendingPostPrice(total)
        return true
    end
    return false
end

local function OnPendingItem(_, slotId, isPending)
    if not isPending or not IP.sv.enabled then return end
    local itemLink = GetItemLink(BAG_BACKPACK, slotId)
    if not itemLink or itemLink == "" then return end
    local _, stack = GetItemInfo(BAG_BACKPACK, slotId)
    stack = (stack and stack > 0) and stack or 1

    local unit, how, info = IP.GoldenPrice(itemLink)
    if not unit then
        if IP.sv.chat then
            Print(zo_strformat("<<t:1>>", itemLink) .. ": TTC has no data for this item, price not changed.")
        end
        return
    end
    local total = NiceRound(unit * stack)

    -- mala pauza, da igra prvo upise svoju cenu, pa je onda zamenimo
    zo_callLater(function()
        if not SetPrice(total) then
            Print("Can't set the price (this trader window is not supported).")
            return
        end
        if IP.sv.chat then
            local name = zo_strformat("<<t:1>>", itemLink)
            local msg = string.format("%s x%d: %s gold", name, stack, Gold(total))
            if stack > 1 then msg = msg .. string.format(" (%s each)", Gold(total / stack)) end
            Print(msg)
        end
    end, 150)
end

------------------------------------------------------------
-- Red "Imperial cena" u opisu predmeta (inventar, banka...)
------------------------------------------------------------
local function AddTooltipLine(tooltip, itemLink, stack)
    IP.lastLink = itemLink
    if not IP.sv.tooltip then return end
    local unit = IP.GoldenPrice(itemLink)
    if not unit then return end
    local text = "Imperial price: " .. Gold(NiceRound(unit))
    if stack and stack > 1 then
        text = text .. "  (x" .. stack .. " = " .. Gold(NiceRound(unit * stack)) .. ")"
    end
    tooltip:AddLine(text, "ZoFontGame", 0.93, 0.80, 0.45)
end

local function HookTooltips()
    -- ItemTooltip je kontrola igre (userdata), pa ide ZO_PostHook, a ne SecurePostHook
    ZO_PostHook(ItemTooltip, "SetBagItem", function(tooltip, bagId, slotIndex)
        local link = GetItemLink(bagId, slotIndex)
        if link and link ~= "" then
            local _, stack = GetItemInfo(bagId, slotIndex)
            AddTooltipLine(tooltip, link, stack)
        end
    end)
end

------------------------------------------------------------
-- Komande: /ipc
------------------------------------------------------------
local function PrintHelp()
    Print("Commands:")
    d("  /ipc on | off     - set the price automatically")
    d("  /ipc adjust -5    - sell 5% below the golden middle (0 = exactly the middle)")
    d("  /ipc chat on | off - chat line with the price")
    d("  /ipc tooltip on | off - 'Imperial price' line in item tooltips")
    d("  /ipc check        - TTC data for the last item you hovered")
end

local function DescribeInfo(itemLink)
    local info = GetTTCInfo(itemLink)
    if not TamrielTradeCentrePrice then
        Print("TTC add-on not found. Check that Tamriel Trade Centre is enabled.")
        return
    end
    if not info then
        Print("TTC has no data for: " .. zo_strformat("<<t:1>>", itemLink))
        return
    end
    Print(zo_strformat("<<t:1>>", itemLink) .. ":")
    local keys = {}
    for k, v in pairs(info) do
        if type(v) ~= "table" and type(v) ~= "function" then table.insert(keys, k) end
    end
    table.sort(keys)
    for _, k in ipairs(keys) do d("  " .. k .. " = " .. tostring(info[k])) end
    local unit, how = IP.GoldenPrice(itemLink)
    if unit then
        d("  => golden middle: " .. Gold(NiceRound(unit)) .. " each (" .. how .. ")")
    end
end

local function HandleSlash(args)
    local cmd, val = zo_strsplit(" ", args or "")
    cmd = cmd and string.lower(cmd) or ""
    local num = tonumber(val)
    local sv = IP.sv

    if cmd == "on" or cmd == "off" then
        sv.enabled = (cmd == "on")
        Print("Automatic pricing: " .. (sv.enabled and "on" or "off"))
    elseif cmd == "adjust" and num then
        sv.adjust = zo_clamp(num, -50, 50)
        Print(string.format("Price adjustment: %+d%% from the golden middle", sv.adjust))
    elseif cmd == "chat" and (val == "on" or val == "off") then
        sv.chat = (val == "on")
    elseif cmd == "check" then
        if IP.lastLink then
            DescribeInfo(IP.lastLink)
        else
            Print("First hover an item in your inventory, then type /ipc check.")
        end
    elseif cmd == "tooltip" and (val == "on" or val == "off") then
        sv.tooltip = (val == "on")
    else
        PrintHelp()
    end
end

------------------------------------------------------------
-- Pokretanje
------------------------------------------------------------
local function OnAddOnLoaded(_, addonName)
    if addonName ~= "ImperialUISuite" or not ImperialUI.IsOn("ImperialPrice") then return end
    EM:UnregisterForEvent(IP.name, EVENT_ADD_ON_LOADED)
    SLASH_COMMANDS["/ipc"] = HandleSlash
    -- posebna podesavanja za svaki server (EU / NA); stara se jednom kopiraju
    local world = GetWorldName()
    if ImperialPrice_SV and ImperialPrice_SV.Default and not ImperialPrice_SV[world] then
        ImperialPrice_SV[world] = ZO_DeepTableCopy(ImperialPrice_SV.Default)
    end
    IP.sv = ZO_SavedVars:NewAccountWide("ImperialPrice_SV", 1, nil, defaults, world)
    EM:RegisterForEvent(IP.name, EVENT_TRADING_HOUSE_PENDING_ITEM_UPDATE, OnPendingItem)
    HookTooltips()
end

EM:RegisterForEvent(IP.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)

end
