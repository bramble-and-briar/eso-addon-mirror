-- Persistent queue of records (sales, listings, guild traders) waiting to be scanned, backed by SavedVariables.
-- Fires "Changed" whenever the pending list changes, "Done" with the record when one is marked as done.
--
-- Records are kept oldest first, but while the screen is open the first one is held in place: a record that
-- arrives in the meantime, even an older one, waits behind it. Otherwise "Done" could remove a QR code that
-- replaced the scanned one a moment before.
local SaleQueue = ZO_InitializingCallbackObject:Subclass()

function SaleQueue:Initialize(savedVars)
    self.savedVars = savedVars
    self.isFirstHeld = false
end

function SaleQueue:HoldFirst()
    self.isFirstHeld = true
end

function SaleQueue:ReleaseFirst()
    self.isFirstHeld = false
    self:SortPending()
end

function SaleQueue:SortPending()
    local pendingSales = self.savedVars.pendingSales
    local held = self.isFirstHeld and table.remove(pendingSales, 1) or nil
    table.sort(pendingSales, function(a, b) return a.timestamp < b.timestamp end)
    if held then
        table.insert(pendingSales, 1, held)
    end
end

function SaleQueue:HasSeen(eventId)
    return self.savedVars.seenEventIds[eventId] ~= nil
end

-- With the QR codes off the record is not even marked as seen: once they are turned on, the next scan
-- still finds the sales of the whole scan window.
function SaleQueue:Add(sale)
    if not self.savedVars.isQrEnabled or self:HasSeen(sale.eventId) then
        return false
    end
    self.savedVars.seenEventIds[sale.eventId] = sale.timestamp
    table.insert(self.savedVars.pendingSales, sale)
    self:SortPending()
    self:FireCallbacks("Changed")
    return true
end

-- For records asked for on demand (guild traders): no seen-id check, so the command can show them again,
-- but never twice in the queue at the same time.
function SaleQueue:AddUnlessPending(record)
    if self:IsPending(record.eventId) then
        return false
    end
    table.insert(self.savedVars.pendingSales, record)
    self:SortPending()
    self:FireCallbacks("Changed")
    return true
end

function SaleQueue:GetCount()
    return #self.savedVars.pendingSales
end

function SaleQueue:GetFirst()
    return self.savedVars.pendingSales[1]
end

function SaleQueue:RemoveFirst()
    if self:GetCount() > 0 then
        table.remove(self.savedVars.pendingSales, 1)
        self:FireCallbacks("Changed")
    end
end

-- "Done" button: the first record leaves the queue but is remembered, so "/tradeqr restore" can bring it back.
function SaleQueue:MarkFirstDone()
    local record = self:GetFirst()
    if not record then
        return
    end
    local recentlyDone = self.savedVars.recentlyDone
    table.insert(recentlyDone, record)
    while #recentlyDone > self.savedVars.recentlyDoneMax do
        table.remove(recentlyDone, 1)
    end
    self:RemoveFirst()
    self:FireCallbacks("Done", record)
end

function SaleQueue:GetRecentlyDoneCount()
    return #self.savedVars.recentlyDone
end

-- Puts the last `count` records marked as done back in the queue (newest first out of the done list).
-- Returns how many were restored. The ESO Helper API ignores records it already has, so scanning one twice is harmless.
function SaleQueue:RestoreRecentlyDone(count)
    local recentlyDone = self.savedVars.recentlyDone
    local restored = 0
    while restored < count and #recentlyDone > 0 do
        local record = table.remove(recentlyDone)
        if not self:IsPending(record.eventId) then
            table.insert(self.savedVars.pendingSales, record)
        end
        restored = restored + 1
    end
    if restored > 0 then
        self:SortPending()
        self:FireCallbacks("Changed")
    end
    return restored
end

function SaleQueue:IsPending(eventId)
    for _, pending in ipairs(self.savedVars.pendingSales) do
        if pending.eventId == eventId then
            return true
        end
    end
    return false
end

function SaleQueue:MoveFirstToEnd()
    if self:GetCount() > 1 then
        local sale = table.remove(self.savedVars.pendingSales, 1)
        table.insert(self.savedVars.pendingSales, sale)
        self:FireCallbacks("Changed")
    end
end

function SaleQueue:PruneSeen(nowS)
    local oldestKeptS = nowS - self.savedVars.seenRetentionSeconds
    for eventId, timestamp in pairs(self.savedVars.seenEventIds) do
        if timestamp < oldestKeptS then
            self.savedVars.seenEventIds[eventId] = nil
        end
    end
end

TradeQR.SaleQueue = SaleQueue
