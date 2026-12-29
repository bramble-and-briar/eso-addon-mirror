-- Entry point: wires SavedVariables, queue, watcher and screen together once the add-on is loaded.
local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(TradeQR.name, EVENT_PLAYER_ACTIVATED)
    TradeQR.saleQueue:PruneSeen(GetTimeStamp())
    TradeQR.saleWatcher:Start()
    TradeQR.listingWatcher:Start()
    TradeQR.activityTracker:Start()
    TradeQR.saleScreen:StartAutoShow()
    TradeQR.pricePanel:Start()
    TradeQR.mailCollector:Start()
    TradeQR.settingsPanel:Start()
end

-- "/tradeqr qr on|off" switches the QR codes (without parameter it tells the current state); while they are off,
-- the commands that need them only print how to turn them on.
local function PrintQRState()
    d(GetString(TradeQR.qrSwitch:IsOn() and TRADEQR_CHAT_QR_ON or TRADEQR_CHAT_QR_OFF))
end

local function OnQRCommand(parameter)
    if parameter == "on" then
        TradeQR.qrSwitch:SetOn(true)
    elseif parameter == "off" then
        TradeQR.qrSwitch:SetOn(false)
    end
    PrintQRState()
end

-- "/tradeqr" opens the screen, "/tradeqr diag" prints the watcher state, "/tradeqr scan" polls now,
-- "/tradeqr audit [n]" lists the own sales in the game history and whether each one got its QR code,
-- "/tradeqr trader" queues the guild traders hired this week,
-- "/tradeqr restore [n]" puts back the last n records marked as done (all the remembered ones without n).
local function RestoreRecentlyDone(countText)
    local count = tonumber(countText) or TradeQR.saleQueue:GetRecentlyDoneCount()
    local restored = TradeQR.saleQueue:RestoreRecentlyDone(count)
    if restored == 0 then
        d(GetString(TRADEQR_CHAT_NOTHING_TO_RESTORE))
        return
    end
    d(zo_strformat(GetString(TRADEQR_CHAT_RESTORED), restored))
    TradeQR.saleScreen:Show()
end

local function OnSlashCommand(arguments)
    local text = string.lower(string.match(arguments or "", "^%s*(.-)%s*$"))
    local command, parameter = string.match(text, "^(%S*)%s*(.-)$")
    if command == "qr" then
        OnQRCommand(parameter)
    elseif command == "diag" then
        TradeQR.diagnostics:Print()
    elseif command == "scan" then
        TradeQR.saleWatcher:PollAllGuilds()
        d(GetString(TRADEQR_CHAT_SCAN_STARTED))
    elseif not TradeQR.qrSwitch:IsOn() then
        PrintQRState()
    elseif command == "restore" then
        RestoreRecentlyDone(parameter)
    elseif command == "audit" then
        TradeQR.saleAudit:Print(tonumber(parameter))
    elseif command == "trader" then
        if TradeQR.traderReporter:QueueCurrentTraders() > 0 then
            TradeQR.saleScreen:Show()
        end
    else
        TradeQR.saleScreen:Show()
    end
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= TradeQR.name then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(TradeQR.name, EVENT_ADD_ON_LOADED)

    local savedVars = ZO_SavedVars:NewAccountWide(TradeQR.savedVariablesName, TradeQR.savedVariablesVersion, nil, TradeQR.defaults)
    -- Left over by 0.1.0 (time-window scanning), no longer used.
    savedVars.lastScanTimestampByGuildId = nil
    -- Saved as a default up to 0.9.0, a constant (TradeQR.scanWindowSeconds) since 0.10.0.
    savedVars.scanWindowSeconds = nil
    local salePayload = TradeQR.SalePayload:New(TradeQR.JsonEncoder:New())
    local saleFees = TradeQR.SaleFees:New()

    TradeQR.qrSwitch = TradeQR.QRSwitch:New(savedVars)
    TradeQR.saleQueue = TradeQR.SaleQueue:New(savedVars)
    TradeQR.saleWatcher = TradeQR.SaleWatcher:New(savedVars, TradeQR.saleQueue)
    TradeQR.listingWatcher = TradeQR.ListingWatcher:New(savedVars, TradeQR.saleQueue)
    TradeQR.traderReporter = TradeQR.TraderReporter:New(TradeQR.saleQueue)
    TradeQR.activityTracker = TradeQR.PlayerActivityTracker:New()
    TradeQR.saleScreen = TradeQR.SaleScreen:New(TradeQR.saleQueue, salePayload, savedVars, TradeQR.activityTracker, saleFees)
    TradeQR.priceHistory = TradeQR.PriceHistory:New()
    TradeQR.mailCollector = TradeQR.SaleMailCollector:New(savedVars, TradeQR.saleQueue, saleFees, TradeQR.priceHistory)
    TradeQR.pricePanel = TradeQR.PricePanel:New(TradeQR.priceHistory, savedVars)
    TradeQR.settingsPanel = TradeQR.SettingsPanel:New(savedVars, TradeQR.qrSwitch)
    TradeQR.diagnostics = TradeQR.Diagnostics:New(TradeQR.saleWatcher, TradeQR.listingWatcher, TradeQR.saleQueue, savedVars, TradeQR.priceHistory, TradeQR.mailCollector)
    TradeQR.saleAudit = TradeQR.SaleAudit:New(TradeQR.saleWatcher, TradeQR.saleQueue)

    -- Queues the recent sales right away instead of at the next poll.
    TradeQR.qrSwitch:RegisterCallback("TurnedOn", function()
        TradeQR.saleWatcher:PollAllGuilds()
    end)

    SLASH_COMMANDS["/tradeqr"] = OnSlashCommand

    EVENT_MANAGER:RegisterForEvent(TradeQR.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(TradeQR.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
