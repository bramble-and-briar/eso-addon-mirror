GoldCap = GoldCap or {}
local GoldCap = GoldCap
GoldCap.name = "GoldCap"
GoldCap.displayName = "GoldCap"
GoldCap.author = "melissive (with Google Gemini)"
GoldCap.version = "1.1.0"

GoldCap.DEFAULTS = {
    -- Window settings
    shown = true,
    showInMenus = true,
    locked = false,
    offsetX = 120,
    offsetY = 120,
    showRecentLoot = true,
    maxRecentLoot = 5,

    -- Pricing settings
    priceSource = "suggested", -- "suggested", "saleAvg", "avg", "min"
    includeRawGold = true,
    vendorBoundAndStolen = true,
    minMarketThreshold = 500,
    deductTraderFee = false,

    -- Crafting / Refining / Deconstruction settings
    trackCrafting = true,
    subtractNonSessionInputs = false,

    -- Session state (persisted across zone loads and /reloadui)
    session = {
        elapsedSeconds = 0,
        isPaused = false,
        marketItemGoldGross = 0,
        vendorFallbackItemGold = 0,
        vendorItemGold = 0,
        rawGold = 0,
        itemCount = 0,
        recentLoot = {},
        sessionItems = {},
    },
}

-- Only count direct gold gains (loot, quests, pickpocketing), never vendor/bank/trade/mail
local LOOT_MONEY_REASONS = {}
local function AddLootMoneyReason(reason)
    if reason ~= nil then
        LOOT_MONEY_REASONS[reason] = true
    end
end

AddLootMoneyReason(CURRENCY_CHANGE_REASON_LOOT)
AddLootMoneyReason(CURRENCY_CHANGE_REASON_LOOT_STOLEN)
AddLootMoneyReason(CURRENCY_CHANGE_REASON_PICKPOCKET)
AddLootMoneyReason(CURRENCY_CHANGE_REASON_QUESTREWARD)
AddLootMoneyReason(CURRENCY_CHANGE_REASON_REWARD)
AddLootMoneyReason(CURRENCY_CHANGE_REASON_KILL)
AddLootMoneyReason(CURRENCY_CHANGE_REASON_PVP_KILL_TRANSFER)

--------------------------------------------------------------------------------
-- Formatting Helpers
--------------------------------------------------------------------------------

function GoldCap:FormatGold(amount)
    amount = math.floor((amount or 0) + 0.5)
    local sign = amount < 0 and "-" or ""
    local str = tostring(math.abs(amount))
    local formatted = str:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
    return sign .. formatted
end

function GoldCap:FormatGoldCompact(amount)
    amount = amount or 0
    local absVal = math.abs(amount)
    local sign = amount < 0 and "-" or ""
    if absVal >= 1000000 then
        return string.format("%s%.2fM", sign, absVal / 1000000)
    elseif absVal >= 10000 then
        return string.format("%s%.1fk", sign, absVal / 1000)
    else
        return self:FormatGold(amount)
    end
end

function GoldCap:FormatDuration(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local hours = math.floor(seconds / 3600)
    local mins = math.floor((seconds % 3600) / 60)
    local secs = seconds % 60
    return string.format("%02d:%02d:%02d", hours, mins, secs)
end

--------------------------------------------------------------------------------
-- Session Lifecycle & Stats
--------------------------------------------------------------------------------

function GoldCap:GetElapsedSeconds()
    local session = self.sv.session
    local total = session.elapsedSeconds or 0
    if not session.isPaused and self.runningSince then
        total = total + math.max(0, GetTimeStamp() - self.runningSince)
    end
    return total
end

function GoldCap:FlushElapsedTime()
    if not self.sv or not self.sv.session then
        return
    end
    local session = self.sv.session
    if not session.isPaused and self.runningSince then
        session.elapsedSeconds = (session.elapsedSeconds or 0) + math.max(0, GetTimeStamp() - self.runningSince)
        self.runningSince = GetTimeStamp()
    end
end

function GoldCap:GetTraderFeeMultiplier()
    return self.sv and self.sv.deductTraderFee and 0.92 or 1.0
end

function GoldCap:GetEntryDisplayPotential(entry)
    if entry.usedMarket then
        local gross = entry.marketGross or entry.potentialTotal or 0
        return gross * self:GetTraderFeeMultiplier()
    end
    return entry.vendorTotal or 0
end

function GoldCap:GetTotals()
    local session = self.sv.session
    local rawGold = self.sv.includeRawGold and (session.rawGold or 0) or 0
    local feeMult = self:GetTraderFeeMultiplier()

    local potentialItemGold
    if session.marketItemGoldGross ~= nil or session.vendorFallbackItemGold ~= nil then
        potentialItemGold = ((session.marketItemGoldGross or 0) * feeMult) + (session.vendorFallbackItemGold or 0)
    else
        -- Backward compatibility with older session data
        potentialItemGold = (session.potentialItemGold or 0) * feeMult
    end

    local potentialTotal = potentialItemGold + rawGold
    local vendorTotal = (session.vendorItemGold or 0) + rawGold
    local elapsed = self:GetElapsedSeconds()

    local potentialPerHour = 0
    local vendorPerHour = 0
    if elapsed >= 1 then
        local hours = elapsed / 3600
        potentialPerHour = potentialTotal / hours
        vendorPerHour = vendorTotal / hours
    end

    return {
        elapsed = elapsed,
        isPaused = session.isPaused,
        rawGold = session.rawGold or 0,
        potentialItemGold = potentialItemGold,
        vendorItemGold = session.vendorItemGold or 0,
        potentialTotal = potentialTotal,
        vendorTotal = vendorTotal,
        potentialPerHour = potentialPerHour,
        vendorPerHour = vendorPerHour,
        itemCount = session.itemCount or 0,
    }
end

function GoldCap:TogglePause()
    local session = self.sv.session
    if session.isPaused then
        session.isPaused = false
        self.runningSince = GetTimeStamp()
    else
        self:FlushElapsedTime()
        session.isPaused = true
        self.runningSince = nil
    end
    self:UpdateUI()
end

function GoldCap:ResetSession()
    local wasPaused = self.sv.session.isPaused
    self.sv.session = {
        elapsedSeconds = 0,
        isPaused = wasPaused,
        marketItemGoldGross = 0,
        vendorFallbackItemGold = 0,
        vendorItemGold = 0,
        rawGold = 0,
        itemCount = 0,
        recentLoot = {},
        sessionItems = {},
    }
    self.runningSince = wasPaused and nil or GetTimeStamp()
    self:UpdateUI()
end

local function CleanZero(value)
    if math.abs(value) < 0.001 then
        return 0
    end
    return value
end

function GoldCap:RecordItemGain(result, source, addToRecent)
    if not result or not result.quantity or result.quantity <= 0 then
        return
    end

    local session = self.sv.session
    local quantity = result.quantity
    local marketGross = result.usedMarket and (result.marketGross or 0) or 0
    local vendorFallback = result.usedMarket and 0 or (result.vendorTotal or 0)
    local vendorTotal = result.vendorTotal or 0

    session.marketItemGoldGross = CleanZero((session.marketItemGoldGross or 0) + marketGross)
    session.vendorFallbackItemGold = CleanZero((session.vendorFallbackItemGold or 0) + vendorFallback)
    session.vendorItemGold = CleanZero((session.vendorItemGold or 0) + vendorTotal)
    session.itemCount = (session.itemCount or 0) + quantity

    -- Track item in the session ledger so refining/deconstructing/crafting it later
    -- subtracts the exact value that was originally recorded this session.
    local itemKey = self:GetItemKey(result.itemLink)
    if itemKey then
        session.sessionItems = session.sessionItems or {}
        local ledger = session.sessionItems[itemKey]
        if not ledger then
            ledger = {
                quantity = 0,
                marketGrossTotal = 0,
                vendorFallbackTotal = 0,
                vendorTotal = 0,
            }
            session.sessionItems[itemKey] = ledger
        end
        ledger.quantity = ledger.quantity + quantity
        ledger.marketGrossTotal = ledger.marketGrossTotal + marketGross
        ledger.vendorFallbackTotal = ledger.vendorFallbackTotal + vendorFallback
        ledger.vendorTotal = ledger.vendorTotal + vendorTotal
    end

    if addToRecent ~= false then
        table.insert(session.recentLoot, 1, {
            itemLink = result.itemLink,
            quantity = quantity,
            marketGross = result.marketGross,
            vendorTotal = vendorTotal,
            usedMarket = result.usedMarket,
            source = source or "loot",
            timestamp = GetTimeStamp(),
        })

        while #session.recentLoot > 20 do
            table.remove(session.recentLoot)
        end
    end
end

function GoldCap:RecordItemConsumption(itemLink, quantity, isStolen)
    if not itemLink or itemLink == "" or not quantity or quantity <= 0 then
        return
    end

    local session = self.sv.session
    session.sessionItems = session.sessionItems or {}

    local remainingToConsume = quantity
    local itemKey = self:GetItemKey(itemLink)
    local ledger = itemKey and session.sessionItems[itemKey]

    -- 1. First subtract any portion of this item that was obtained during the current session
    if ledger and ledger.quantity > 0 then
        local sessionConsumed = math.min(remainingToConsume, ledger.quantity)
        local ratio = sessionConsumed / ledger.quantity

        local subMarketGross = ledger.marketGrossTotal * ratio
        local subVendorFallback = ledger.vendorFallbackTotal * ratio
        local subVendorTotal = ledger.vendorTotal * ratio

        session.marketItemGoldGross = CleanZero((session.marketItemGoldGross or 0) - subMarketGross)
        session.vendorFallbackItemGold = CleanZero((session.vendorFallbackItemGold or 0) - subVendorFallback)
        session.vendorItemGold = CleanZero((session.vendorItemGold or 0) - subVendorTotal)
        session.itemCount = math.max(0, (session.itemCount or 0) - sessionConsumed)

        ledger.quantity = ledger.quantity - sessionConsumed
        ledger.marketGrossTotal = CleanZero(ledger.marketGrossTotal - subMarketGross)
        ledger.vendorFallbackTotal = CleanZero(ledger.vendorFallbackTotal - subVendorFallback)
        ledger.vendorTotal = CleanZero(ledger.vendorTotal - subVendorTotal)

        if ledger.quantity <= 0 then
            session.sessionItems[itemKey] = nil
        end

        remainingToConsume = remainingToConsume - sessionConsumed
    end

    -- 2. Optionally subtract pre-session inputs if the user enabled full crafting profit/loss mode
    if remainingToConsume > 0 and self.sv.subtractNonSessionInputs then
        local result = self:EvaluateItem(itemLink, remainingToConsume, isStolen)
        if result then
            local subMarketGross = result.usedMarket and (result.marketGross or 0) or 0
            local subVendorFallback = result.usedMarket and 0 or (result.vendorTotal or 0)
            local subVendorTotal = result.vendorTotal or 0

            session.marketItemGoldGross = CleanZero((session.marketItemGoldGross or 0) - subMarketGross)
            session.vendorFallbackItemGold = CleanZero((session.vendorFallbackItemGold or 0) - subVendorFallback)
            session.vendorItemGold = CleanZero((session.vendorItemGold or 0) - subVendorTotal)
        end
    end
end

function GoldCap:PrintSummary()
    local t = self:GetTotals()
    local feeTag = self.sv.deductTraderFee and " [-8% trader fee]" or ""
    d(string.format("|cFFD700[GoldCap]|r Session Summary (%s%s)%s",
        self:FormatDuration(t.elapsed),
        t.isPaused and " - PAUSED" or "",
        feeTag))
    d(string.format("  Potential: |cFFD700%s g|r (|c00FF88%s g/hr|r)",
        self:FormatGold(t.potentialTotal),
        self:FormatGold(t.potentialPerHour)))
    d(string.format("  Raw Vendor: |cCCCCCC%s g|r (|cCCCCCC%s g/hr|r)",
        self:FormatGold(t.vendorTotal),
        self:FormatGold(t.vendorPerHour)))
    d(string.format("  Raw Gold Looted: |cFFD700%s g|r | Items Looted: %s",
        self:FormatGold(t.rawGold),
        self:FormatGold(t.itemCount)))

    local recent = self.sv.session.recentLoot
    if #recent > 0 then
        d("  Recent Loot:")
        local limit = math.min(#recent, 5)
        for i = 1, limit do
            local entry = recent[i]
            local qtyText = entry.quantity > 1 and (" x" .. entry.quantity) or ""
            d(string.format("    %s%s — Potential: |cFFD700%s g|r | Vendor: |cCCCCCC%s g|r",
                entry.itemLink,
                qtyText,
                self:FormatGold(self:GetEntryDisplayPotential(entry)),
                self:FormatGold(entry.vendorTotal)))
        end
    end
end

--------------------------------------------------------------------------------
-- Event Handlers
--------------------------------------------------------------------------------

local function OnLootReceived(eventCode, receivedBy, itemName, quantity, soundCategory, lootType, isSelf, isPickpocketLoot, questItemIcon, itemId, isStolen)
    if not isSelf then
        return
    end
    if GoldCap.sv.session.isPaused then
        return
    end
    if lootType ~= LOOT_TYPE_ITEM then
        return
    end
    if not itemName or itemName == "" or not quantity or quantity <= 0 then
        return
    end

    local result = GoldCap:EvaluateItem(itemName, quantity, isStolen or isPickpocketLoot)
    if not result then
        return
    end

    GoldCap:RecordItemGain(result, "loot", true)
    GoldCap:UpdateUI()
end

local function OnMoneyUpdate(eventCode, newMoney, oldMoney, reason)
    if GoldCap.sv.session.isPaused then
        return
    end
    local delta = (newMoney or 0) - (oldMoney or 0)
    if delta <= 0 then
        return
    end
    if not LOOT_MONEY_REASONS[reason] then
        return
    end

    local session = GoldCap.sv.session
    session.rawGold = (session.rawGold or 0) + delta
    GoldCap:UpdateUI()
end

local function OnPlayerDeactivated()
    GoldCap:FlushElapsedTime()
    GoldCap.runningSince = nil
end

local function OnPlayerActivated()
    if GoldCap.sv and GoldCap.sv.session and not GoldCap.sv.session.isPaused then
        if not GoldCap.runningSince then
            GoldCap.runningSince = GetTimeStamp()
        end
    end
    GoldCap:UpdateUI()
end

--------------------------------------------------------------------------------
-- Slash Commands
--------------------------------------------------------------------------------

local function HandleSlashCommand(args)
    local cmd = string.lower((args or ""):gsub("^%s+", ""):gsub("%s+$", ""))

    if cmd == "" or cmd == "toggle" then
        GoldCap:SetShown(not GoldCap.sv.shown)
    elseif cmd == "show" then
        GoldCap:SetShown(true)
    elseif cmd == "hide" then
        GoldCap:SetShown(false)
    elseif cmd == "reset" then
        GoldCap:ResetSession()
        d("|cFFD700[GoldCap]|r Session reset.")
    elseif cmd == "pause" or cmd == "resume" then
        GoldCap:TogglePause()
        d("|cFFD700[GoldCap]|r Session " .. (GoldCap.sv.session.isPaused and "paused." or "resumed."))
    elseif cmd == "lock" then
        GoldCap:SetLocked(not GoldCap.sv.locked)
        d("|cFFD700[GoldCap]|r Window " .. (GoldCap.sv.locked and "locked." or "unlocked."))
    elseif cmd == "fee" or cmd == "fees" then
        GoldCap.sv.deductTraderFee = not GoldCap.sv.deductTraderFee
        GoldCap:UpdateUI()
        d("|cFFD700[GoldCap]|r 8% Guild Trader fee deduction " .. (GoldCap.sv.deductTraderFee and "enabled." or "disabled."))
    elseif cmd == "summary" then
        GoldCap:PrintSummary()
    else
        d("|cFFD700[GoldCap]|r Commands:")
        d("  /gc (or /gc toggle) - Show or hide tracker")
        d("  /gc reset - Reset session timer and totals")
        d("  /gc pause - Pause or resume session tracking")
        d("  /gc lock - Lock or unlock window position")
        d("  /gc fee - Toggle 8% guild trader fee deduction")
        d("  /gc summary - Print detailed session summary to chat")
    end
end

--------------------------------------------------------------------------------
-- Initialization
--------------------------------------------------------------------------------

function GoldCap:Init()
    self.sv = ZO_SavedVars:NewAccountWide("GoldCapSavedVars", 1, nil, self.DEFAULTS, GetWorldName())

    if not self.sv.session.isPaused then
        self.runningSince = GetTimeStamp()
    end

    self:InitUI()
    self:InitSettings()
    if self.InitCrafting then
        self:InitCrafting()
    end

    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_LOOT_RECEIVED, OnLootReceived)
    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_MONEY_UPDATE, OnMoneyUpdate)
    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_PLAYER_DEACTIVATED, OnPlayerDeactivated)
    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)

    -- Refresh timer and g/hr every second
    EVENT_MANAGER:RegisterForUpdate(self.name .. "Tick", 1000, function()
        if not self.sv.session.isPaused then
            self:UpdateUI()
        end
    end)

    SLASH_COMMANDS["/gc"] = HandleSlashCommand
    SLASH_COMMANDS["/goldcap"] = HandleSlashCommand
end

local function OnAddOnLoaded(eventCode, addOnName)
    if addOnName ~= GoldCap.name then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(GoldCap.name, EVENT_ADD_ON_LOADED)
    GoldCap:Init()
end

EVENT_MANAGER:RegisterForEvent(GoldCap.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
