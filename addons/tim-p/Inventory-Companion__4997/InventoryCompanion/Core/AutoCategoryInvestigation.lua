local this = InventoryCompanion
local investigation = {}
this.AutoCategoryInvestigation = investigation

local active
local eventName = "InventoryCompanion_AutoCategoryInvestigation"
local markerKey = "__ic_fco_deconstruct"

function investigation.IsRunning()
    return active ~= nil
end

local function UniqueId(bag, slot)
    local link = GetItemLink(bag, slot)
    if type(link) ~= "string" or link == "" then return nil end
    local id = GetItemUniqueId(bag, slot)
    if id == nil then return nil end
    return Id64ToString(id)
end

local function Record(work, text)
    work.lines[#work.lines + 1] = string.format("ms=%s %s", tostring(GetGameTimeMilliseconds()), text)
end

function investigation.RecordEmptyLink(bag, slot, ruleKey)
    if active == nil then return end
    active.emptyLinkChecks = active.emptyLinkChecks + 1
    if active.emptyLinkChecks <= 10 then
        Record(active, string.format("empty-link predicate bag=%s slot=%s rule=%s",
            tostring(bag), tostring(slot), tostring(ruleKey)))
    end
end

local function Snapshot(work, label)
    Record(work, string.format("%s: sourceLink=%s sourceId=%s targetLink=%s targetId=%s fault=%s",
        label, tostring(GetItemLink(work.sourceBag, work.sourceSlot)),
        tostring(UniqueId(work.sourceBag, work.sourceSlot)),
        tostring(GetItemLink(work.targetBag, work.targetSlot)),
        tostring(UniqueId(work.targetBag, work.targetSlot)),
        tostring(this.AutoCategoryIntegration.IsFaulted())))
    if type(PLAYER_INVENTORY) ~= "table" or type(PLAYER_INVENTORY.inventories) ~= "table" then
        Record(work, "row scans unavailable: player inventory is not ready")
        return
    end
    for _, inventoryType in ipairs({ INVENTORY_BACKPACK, INVENTORY_BANK }) do
        local inventory = PLAYER_INVENTORY.inventories[inventoryType]
        if inventory and inventory.listView then
            local rows = ZO_ScrollList_GetDataList(inventory.listView)
            if type(rows) ~= "table" then
                Record(work, "row scan inventory=" .. tostring(inventoryType) .. " has no data list")
            else
                local count, matches = 0, 0
                for _, row in ipairs(rows) do
                    count = count + 1
                    local data = row.data
                    if data and ((data.bagId == work.sourceBag and data.slotIndex == work.sourceSlot)
                        or (data.bagId == work.targetBag and data.slotIndex == work.targetSlot)) then
                        matches = matches + 1
                        Record(work, string.format("row inventory=%s bag=%s slot=%s link=%s uid=%s category=%s",
                            tostring(inventoryType), tostring(data.bagId), tostring(data.slotIndex),
                            tostring(data.itemLink or data.lnk), tostring(data.uid),
                            tostring(data.AC_categoryName)))
                    end
                end
                Record(work, string.format("row scan inventory=%s rows=%d relevant=%d context=%s filter=%s",
                    tostring(inventoryType), count, matches, tostring(inventory.currentContext),
                    tostring(inventory.currentFilter)))
            end
        else
            Record(work, "row scan inventory=" .. tostring(inventoryType) .. " unavailable")
        end
    end
end

local function Finish(work, outcome)
    if active ~= work then return end
    active = nil
    EVENT_MANAGER:UnregisterForEvent(eventName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    Record(work, "Empty-link predicate checks: " .. work.emptyLinkChecks)
    Record(work, "Outcome: " .. outcome)
    if this.autoCategoryFailureTraceback then
        for line in (this.autoCategoryFailureTraceback .. "\n"):gmatch("(.-)\n") do
            work.lines[#work.lines + 1] = line
        end
    end
    local report, reason = this.DiagnosticLog.RecordTestReport(work.lines)
    if not report then
        this.Utils.UserError("AutoCategory investigation report could not be saved: " .. tostring(reason),
            "AutoCategory investigation")
        return
    end
    d(string.format("[InventoryCompanion] AutoCategory investigation: %s Report #%d; /reloadui or log out to save it.",
        outcome, report.sequence))
end

local function ContextMatches(work)
    local context = this.GetItemTransferContext()
    return context ~= nil and context.key == "bank" and context.bagId == work.targetBag
end

local function Poll(work, returning, attempts)
    if active ~= work then return end
    if not ContextMatches(work) then
        Finish(work, "Bank context changed; stopped. Check the original and destination slots.")
        return
    end
    local sourceId = UniqueId(work.sourceBag, work.sourceSlot)
    local targetId = UniqueId(work.targetBag, work.targetSlot)
    local settled = returning and sourceId == work.id and GetItemLink(work.targetBag, work.targetSlot) == ""
        or not returning and GetItemLink(work.sourceBag, work.sourceSlot) == "" and targetId == work.id
    if settled then
        Snapshot(work, returning and "return settled" or "deposit settled")
        if returning then
            zo_callLater(function()
                if active == work then
                    Snapshot(work, "final")
                    if ContextMatches(work) and UniqueId(work.sourceBag, work.sourceSlot) == work.id
                        and GetItemLink(work.targetBag, work.targetSlot) == "" then
                        Finish(work, "Item returned to its original slot.")
                    else
                        Finish(work, "Item or bank changed after return; check both slots.")
                    end
                end
            end, 1000)
        else
            zo_callLater(function()
                if active ~= work then return end
                Snapshot(work, "before return")
                if not ContextMatches(work) or GetItemLink(work.sourceBag, work.sourceSlot) ~= ""
                    or UniqueId(work.targetBag, work.targetSlot) ~= work.id then
                    Finish(work, "Slots or bank changed before return; stopped. Check the item.")
                    return
                end
                local moved, failure = CallSecureProtected("RequestMoveItem",
                    work.targetBag, work.targetSlot, work.sourceBag, work.sourceSlot, 1)
                Record(work, "Return request: " .. tostring(moved) .. " " .. tostring(failure))
                if not moved then
                    Finish(work, "Return request failed; check the bank for the item.")
                    return
                end
                zo_callLater(function() Poll(work, true, 1) end, 200)
            end, 1000)
        end
        return
    end
    if attempts >= 15 then
        Snapshot(work, "move timeout")
        Finish(work, "Move did not settle as expected; check the original and destination slots.")
        return
    end
    zo_callLater(function() Poll(work, returning, attempts + 1) end, 200)
end

function investigation.Start(work)
    assert(active == nil, "AutoCategory investigation is already running")
    if this.IsItemTransferWorkBusy() then
        this.Utils.UserError("A storage transfer started; no test item was moved.", "AutoCategory investigation")
        return
    end
    local available = this.FCOItemSaver.IsMarkerAvailable(markerKey)
    if not ContextMatches(work) or not available or not this.DiagnosticLog.IsAvailable()
        or not this.AutoCategoryIntegration.IsEditorActive()
        or UniqueId(work.sourceBag, work.sourceSlot) ~= work.id
        or GetSlotStackSize(work.sourceBag, work.sourceSlot) ~= 1
        or GetItemLink(work.targetBag, work.targetSlot) ~= ""
        or IsItemPlayerLocked(work.sourceBag, work.sourceSlot) ~= false
        or IsItemStolen(work.sourceBag, work.sourceSlot) ~= false
        or not this.FCOItemSaver.ReadMarker(markerKey, work.sourceBag, work.sourceSlot) then
        this.Utils.UserError("Test item, empty destination, or bank changed; no item was moved.",
            "AutoCategory investigation")
        return
    end
    work.lines = { "[InventoryCompanion AutoCategory bank investigation]",
        string.format("item=%s id=%s source=%s:%s target=%s:%s",
            work.link, work.id, work.sourceBag, work.sourceSlot, work.targetBag, work.targetSlot) }
    work.emptyLinkChecks = 0
    active = work
    EVENT_MANAGER:RegisterForEvent(eventName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
        function(_, bag, slot, _, _, reason, delta)
            if active ~= work then return end
            if (bag == work.sourceBag and slot == work.sourceSlot)
                or (bag == work.targetBag and slot == work.targetSlot) then
                Record(work, string.format("slot event bag=%s slot=%s reason=%s delta=%s",
                    tostring(bag), tostring(slot), tostring(reason), tostring(delta)))
                Snapshot(work, "slot event")
            end
        end)
    Snapshot(work, "before deposit")
    local moved, failure = CallSecureProtected("RequestMoveItem",
        work.sourceBag, work.sourceSlot, work.targetBag, work.targetSlot, 1)
    Record(work, "Deposit request: " .. tostring(moved) .. " " .. tostring(failure))
    if not moved then
        Finish(work, "Deposit request failed; check the item.")
        return
    end
    zo_callLater(function() Poll(work, false, 1) end, 200)
end

function investigation.RunIfBankOpen()
    local context = this.GetItemTransferContext()
    if not context or context.key ~= "bank" then return false end
    if active then
        this.Utils.UserError("AutoCategory investigation is already running.", "AutoCategory investigation")
        return true
    end
    if this.IsItemTransferWorkBusy() then
        this.Utils.UserError("Wait for the current storage transfer to finish before starting the investigation.",
            "AutoCategory investigation")
        return true
    end
    if not this.DiagnosticLog.IsAvailable() or this.AutoCategoryIntegration.IsFaulted()
        or not this.AutoCategoryIntegration.IsEditorActive() then
        this.Utils.UserError("Diagnostic logging must be available and AutoCategory synchronization active before the test.",
            "AutoCategory investigation")
        return true
    end
    local available, reason = this.FCOItemSaver.IsMarkerAvailable(markerKey)
    if not available then
        this.Utils.UserError("Deconstruction marker unavailable: " .. tostring(reason), "AutoCategory investigation")
        return true
    end
    local targetSlot = FindFirstEmptySlotInBag(context.bagId)
    if targetSlot == nil then
        this.Utils.UserError("The bank needs an empty slot for the test.", "AutoCategory investigation")
        return true
    end
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local link = GetItemLink(BAG_BACKPACK, slot)
        if type(link) == "string" and link ~= "" and GetSlotStackSize(BAG_BACKPACK, slot) == 1
            and IsItemPlayerLocked(BAG_BACKPACK, slot) == false and IsItemStolen(BAG_BACKPACK, slot) == false
            and this.FCOItemSaver.ReadMarker(markerKey, BAG_BACKPACK, slot) then
            local id = UniqueId(BAG_BACKPACK, slot)
            if id ~= nil and id ~= "0" then
                ZO_Dialogs_ShowDialog("InventoryCompanion_AUTOCATEGORY_INVESTIGATION", {
                    sourceBag = BAG_BACKPACK, sourceSlot = slot, targetBag = context.bagId,
                    targetSlot = targetSlot, id = id, link = link,
                })
                return true
            end
        end
    end
    this.Utils.UserError("No unlocked, non-stolen, single item marked for deconstruction was found in the backpack.",
        "AutoCategory investigation")
    return true
end

function investigation.Run()
    if not investigation.RunIfBankOpen() then
        this.Utils.UserError("Open a personal bank before starting the investigation.", "AutoCategory investigation")
    end
end

SLASH_COMMANDS["/icbankinvestigation"] = investigation.Run
