-- False's Improved Trade Menu: adds up TTC's suggested range (min ~ max) plus offered gold for each side of the trade window.
FalsesImprovedTradeMenu = { name = "FalsesImprovedTradeMenu" }
local TT = FalsesImprovedTradeMenu

local MAX_OVER_MIN = 1.25 -- TTC shows its suggested range as X ~ X * 1.25
local WIDTH = 350
local NET_WIDTH = 265 -- leaves room for the game's "Ready" text on the same row
local FONTS = { "ZoFontGame", "ZoFontGameSmall" }
-- Colors match the game's item quality colors.
-- How far apart the offers are, in percent of yours, whichever side is ahead. Highest first.
local EVEN_WITHIN = 7
local RATINGS = {
    { percent = 28, name = "Amazing", color = "EECA2A" },
    { percent = 21, name = "Great", color = "A02EF7" },
    { percent = 14, name = "Good", color = "3A92FF" },
    { percent = EVEN_WITHIN, name = "Fair", color = "2DC50E" },
}
local labels = {}
local netLabel
local refreshQueued = false

local function UnitPrice(itemLink)
    -- An item TTC can't read counts as "no price" instead of breaking the total.
    local ok, info = pcall(function() return TamrielTradeCentrePrice:GetPriceInfo(itemLink) end)
    if ok and info then return info.SuggestedPrice end
end

-- Returns min total, max total, items in the trade, items without a suggested price, gold offered
function TT.GetTotals(who)
    local min, items, unpriced = 0, 0, 0
    for slot = 1, TRADE_NUM_SLOTS do
        local _, _, stack = GetTradeItemInfo(who, slot)
        if stack and stack > 0 then
            items = items + 1
            local price = UnitPrice(GetTradeItemLink(who, slot, LINK_STYLE_DEFAULT))
            if price then
                min = min + price * stack
            else
                unpriced = unpriced + 1
            end
        end
    end
    -- Gold is worth exactly itself, so it goes on both ends without the TTC markup.
    local gold = GetTradeMoneyOffer(who) or 0
    return min + gold, min * MAX_OVER_MIN + gold, items, unpriced, gold
end

function TT.FormatRange(min, max)
    local text = TamrielTradeCentre:FormatNumber(min, 0)
    if max and max > min then text = text .. " ~ " .. TamrielTradeCentre:FormatNumber(max, 0) end
    return text
end

function TT.FormatSigned(value)
    if value == 0 then return "0" end
    return (value < 0 and "-" or "+") .. TamrielTradeCentre:FormatNumber(zo_abs(value), 0)
end

function TT.GetText(who)
    local min, max, items, unpriced, gold = TT.GetTotals(who)
    if items == 0 and gold == 0 then return "" end
    local text = who == TRADE_ME and "Your total : " or "Their total : "
    if unpriced == items and gold == 0 then return text .. "no TTC price" end
    text = text .. TT.FormatRange(min, max)
    if unpriced > 0 then
        text = text .. string.format(" |cFF6666(%d no price)|r", unpriced)
    end
    return text
end

-- Net = what they offer minus what you offer, low end against low end and high end against high end.
function TT.GetNetText()
    local myMin, myMax, myItems, myUnpriced, myGold = TT.GetTotals(TRADE_ME)
    local theirMin, theirMax, theirItems, theirUnpriced, theirGold = TT.GetTotals(TRADE_THEM)
    if myItems + theirItems + myGold + theirGold == 0 then return "" end

    local low, high = zo_round(theirMin) - zo_round(myMin), zo_round(theirMax) - zo_round(myMax)
    if low > high then low, high = high, low end

    -- Compares the middle of each range. No percentage if you're offering nothing priced.
    local mine, theirs = myMin + myMax, theirMin + theirMax
    local percent = mine > 0 and (theirs - mine) / mine * 100 or nil

    local name, color, signed
    if low == 0 and high == 0 then
        name, color, percent = "Even", "FFFFFF", nil
    elseif not percent then
        name, color = "You're up", "FFFFFF"
    elseif zo_abs(percent) < EVEN_WITHIN then
        name, color, signed = "Even", "FFFFFF", true
    else
        for _, rating in ipairs(RATINGS) do
            if zo_abs(percent) >= rating.percent then
                name, color = rating.name .. (percent > 0 and " for you" or " for them"), rating.color
                break
            end
        end
    end

    local range
    if signed or (low < 0 and high > 0) then
        range = TT.FormatSigned(low)
        if high > low then range = range .. " ~ " .. TT.FormatSigned(high) end
    elseif low < 0 then
        range = TT.FormatRange(-high, -low)
    else
        range = TT.FormatRange(low, high)
    end
    local percentText = percent and string.format(" (%+.0f%%)", percent) or ""
    local text = string.format("|c%s%s%s : %s|r", color, name, percentText, range)
    if myUnpriced + theirUnpriced > 0 then text = text .. " |cFF6666(?)|r" end
    return text
end

local function SetFitted(label, text, width)
    label:SetFont(FONTS[1])
    label:SetText(text)
    if label:GetTextWidth() > width then label:SetFont(FONTS[2]) end
end

local function Refresh()
    refreshQueued = false
    for who, label in pairs(labels) do
        SetFitted(label, TT.GetText(who), WIDTH)
    end
    SetFitted(netLabel, TT.vars.showNet and TT.GetNetText() or "", NET_WIDTH)
end

-- Waits a moment so the game has finished adding or removing the item first.
local function QueueRefresh()
    if refreshQueued then return end
    refreshQueued = true
    zo_callLater(Refresh, 50)
end

local function CreateLabel(name, point, relativeTo, relativePoint, offsetY)
    local label = WINDOW_MANAGER:CreateControl(name, ZO_Trade, CT_LABEL)
    label:SetFont(FONTS[1])
    label:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
    label:SetAnchor(point, relativeTo, relativePoint, 0, offsetY)
    return label
end

local function OnLoaded(_, addonName)
    if addonName ~= TT.name then return end
    EVENT_MANAGER:UnregisterForEvent(TT.name, EVENT_ADD_ON_LOADED)

    FalsesImprovedTradeMenuVars = FalsesImprovedTradeMenuVars or { showNet = true }
    TT.vars = FalsesImprovedTradeMenuVars

    -- All three lines sit in the gap between the two offers.
    netLabel = CreateLabel("FalsesImprovedTradeMenuNet", TOPRIGHT, ZO_TradeTheirControls, BOTTOMRIGHT, 0)
    labels[TRADE_THEM] = CreateLabel("FalsesImprovedTradeMenuTheirs", TOPLEFT, ZO_TradeTheirControls, BOTTOMLEFT, 24)
    labels[TRADE_ME] = CreateLabel("FalsesImprovedTradeMenuMine", BOTTOMLEFT, ZO_TradeMyControls, TOPLEFT, -40)

    SLASH_COMMANDS["/tradenet"] = function()
        TT.vars.showNet = not TT.vars.showNet
        Refresh()
        CHAT_ROUTER:AddSystemMessage("False's Improved Trade Menu: net line " .. (TT.vars.showNet and "on" or "off"))
    end

    for _, event in ipairs({
        EVENT_TRADE_INVITE_ACCEPTED, EVENT_TRADE_ITEM_ADDED,
        EVENT_TRADE_ITEM_REMOVED, EVENT_TRADE_ITEM_UPDATED,
        EVENT_TRADE_MONEY_CHANGED,
    }) do
        EVENT_MANAGER:RegisterForEvent(TT.name, event, QueueRefresh)
    end
end

EVENT_MANAGER:RegisterForEvent(TT.name, EVENT_ADD_ON_LOADED, OnLoaded)
