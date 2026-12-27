-- On/off switch of the QR codes (settings panel or "/tradeqr qr on|off"), saved for the account.
-- Fires "TurnedOn" when it goes from off to on.
-- The QR codes are useful only with the phone app, the price panel is useful to everybody: a new install
-- starts with the QR codes off. Accounts that already used them before the switch existed (0.8.0) keep them on.
--
-- While off, SaleQueue refuses new records and SaleScreen never opens by itself. SaleWatcher keeps polling,
-- because its requests also feed the history cache read by the price panel.
local QRSwitch = ZO_InitializingCallbackObject:Subclass()

function QRSwitch:Initialize(savedVars)
    self.savedVars = savedVars
    if self.savedVars.isQrEnabled == nil then
        self.savedVars.isQrEnabled = self:HasUsedQRCodes()
    end
end

function QRSwitch:IsOn()
    return self.savedVars.isQrEnabled
end

function QRSwitch:SetOn(isOn)
    local wasOn = self:IsOn()
    self.savedVars.isQrEnabled = isOn
    if isOn and not wasOn then
        self:FireCallbacks("TurnedOn")
    end
end

function QRSwitch:HasUsedQRCodes()
    return self.savedVars.listingSequence > 0
        or #self.savedVars.pendingSales > 0
        or #self.savedVars.recentlyDone > 0
        or next(self.savedVars.seenEventIds) ~= nil
end

TradeQR.QRSwitch = QRSwitch
