-- Shows the prices paid in the guild whose store is open next to the official "create listing" gamepad screen.
--
-- That screen uses the left tooltip for the item and leaves the right one free: the panel is the official
-- right tooltip, so nothing of the store UI is replaced or hooked. Gamepad UI only (the one used on console).
local PricePanel = ZO_InitializingObject:Subclass()

local GOLD_ICON = "|t32:32:EsoUI/Art/currency/currency_gold.dds|t"
local SECONDS_PER_DAY = 24 * 60 * 60
-- Below this unit price one decimal matters (materials sold in stacks).
local DECIMAL_PRICE_LIMIT = 100

function PricePanel:Initialize(priceHistory, savedVars)
    self.priceHistory = priceHistory
    self.savedVars = savedVars
end

function PricePanel:Start()
    if not TRADING_HOUSE_CREATE_LISTING_GAMEPAD_SCENE then
        return
    end
    TRADING_HOUSE_CREATE_LISTING_GAMEPAD_SCENE:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            self:Show()
        elseif newState == SCENE_HIDING then
            self:Hide()
        end
    end)
end

function PricePanel:Show()
    if not self.savedVars.isPricePanelEnabled then
        return
    end
    -- Set by the official screen (SetupListing) before its scene is pushed.
    local bagId = TRADING_HOUSE_CREATE_LISTING_GAMEPAD.itemBag
    local slotIndex = TRADING_HOUSE_CREATE_LISTING_GAMEPAD.itemIndex
    if not bagId or not slotIndex then
        return
    end
    local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT)
    if not itemLink or itemLink == "" then
        return
    end
    local guildId, guildName = GetCurrentTradingHouseGuildDetails()
    local stats = self.priceHistory:GetStats(itemLink, guildId)
    local text = self:BuildText(guildName, stats, GetSlotStackSize(bagId, slotIndex), GetTimeStamp())
    GAMEPAD_TOOLTIPS:LayoutTextBlockTooltip(GAMEPAD_RIGHT_TOOLTIP, text)
end

function PricePanel:Hide()
    GAMEPAD_TOOLTIPS:Reset(GAMEPAD_RIGHT_TOOLTIP)
end

function PricePanel:BuildText(guildName, stats, stackSize, nowS)
    local lines = { GetString(TRADEQR_PRICES_TITLE), guildName, "" }
    if stats.saleCount == 0 then
        table.insert(lines, GetString(TRADEQR_PRICES_NONE))
    else
        table.insert(lines, string.format(GetString(TRADEQR_PRICES_COUNT), stats.saleCount))
        table.insert(lines, self:BuildPriceLine(TRADEQR_PRICES_MEDIAN, stats.medianUnitPrice))
        table.insert(lines, self:BuildPriceLine(TRADEQR_PRICES_MIN, stats.minUnitPrice))
        table.insert(lines, self:BuildPriceLine(TRADEQR_PRICES_MAX, stats.maxUnitPrice))
        table.insert(lines, string.format("%s (%s)", self:BuildPriceLine(TRADEQR_PRICES_LAST, stats.lastUnitPrice), self:FormatAge(stats.lastSaleS, nowS)))
        if stackSize > 1 then
            table.insert(lines, "")
            local label = string.format(GetString(TRADEQR_PRICES_STACK), stackSize)
            table.insert(lines, string.format("%s: %s %s", label, self:FormatPrice(stats.medianUnitPrice * stackSize), GOLD_ICON))
        end
    end
    table.insert(lines, "")
    table.insert(lines, self:BuildHistoryLine(stats, nowS))
    return table.concat(lines, "\n")
end

function PricePanel:BuildPriceLine(labelId, price)
    return string.format("%s: %s %s", GetString(labelId), self:FormatPrice(price), GOLD_ICON)
end

-- Tells how much history the numbers rest on, so few sales are not mistaken for a rare item.
function PricePanel:BuildHistoryLine(stats, nowS)
    if not stats.oldestSaleS then
        return GetString(TRADEQR_PRICES_HISTORY_EMPTY)
    end
    return string.format(GetString(TRADEQR_PRICES_HISTORY), ZO_CommaDelimitNumber(stats.historySales), self:FormatAge(stats.oldestSaleS, nowS))
end

function PricePanel:FormatPrice(price)
    if price < DECIMAL_PRICE_LIMIT and price % 1 ~= 0 then
        return string.format("%.1f", price)
    end
    return ZO_CommaDelimitNumber(math.floor(price + 0.5))
end

function PricePanel:FormatAge(timestampS, nowS)
    local days = math.floor((nowS - timestampS) / SECONDS_PER_DAY)
    if days < 1 then
        return GetString(TRADEQR_PRICES_AGE_TODAY)
    end
    return string.format(GetString(TRADEQR_PRICES_AGE_DAYS), days)
end

TradeQR.PricePanel = PricePanel
