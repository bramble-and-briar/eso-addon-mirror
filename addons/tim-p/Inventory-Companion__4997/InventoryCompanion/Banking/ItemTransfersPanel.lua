InventoryCompanion = InventoryCompanion or {}
local this = InventoryCompanion

local panel, rows, status, instruction, resultLabel, resultDetails
local cards = {}
local activeScene, displayedContext, visitContext
local displayedProfile, displayedRules
local cachedRows, cachedProfile, cachedRules
local generation, pendingRefresh = 0, nil
local stripAdded, initialized, wasRunning = false, false, false
local eventName = "InventoryCompanion_ItemTransfersPanel"
local TRANSFER_BAGS = {
    BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK,
    BAG_HOUSE_BANK_ONE, BAG_HOUSE_BANK_TWO, BAG_HOUSE_BANK_THREE, BAG_HOUSE_BANK_FOUR, BAG_HOUSE_BANK_FIVE,
    BAG_HOUSE_BANK_SIX, BAG_HOUSE_BANK_SEVEN, BAG_HOUSE_BANK_EIGHT, BAG_HOUSE_BANK_NINE, BAG_HOUSE_BANK_TEN,
}
local lastIconWarning
local ROW_HEIGHT = 38
local SECTION_GAP = 12
local DIRECTIONS = { "Withdraw", "Deposit" }
local BAG_COLOUR = { r = 0.4, g = 0.75, b = 1 }
local BANK_COLOUR = { r = 1, g = 0.82, b = 0.4 }
local hoveredTile

local function ClearHoveredTooltip()
    if hoveredTile then
        ClearTooltip(InformationTooltip)
        hoveredTile = nil
    end
end

local function SetActionColour(tile, colour, targetColour)
    GetControl(tile, "Icon"):SetColor(colour.r, colour.g, colour.b, 1)
    GetControl(tile, "Text"):SetColor(colour.r, colour.g, colour.b, 1)
    GetControl(tile, "TargetIcon"):SetColor(targetColour.r, targetColour.g, targetColour.b, 1)
end

local function UpdateActionColours()
    for _, card in ipairs(cards) do
        if not card:IsHidden() then
            SetActionColour(GetControl(card, "Withdraw"), BANK_COLOUR, BAG_COLOUR)
            SetActionColour(GetControl(card, "Deposit"), BAG_COLOUR, BANK_COLOUR)
        end
    end
    local bag = "|cBBBBBB" .. zo_iconFormatInheritColor("EsoUI/Art/Tooltips/icon_bag.dds", 16, 16) .. "|r"
    local bank = "|cBBBBBB" .. zo_iconFormatInheritColor("EsoUI/Art/Tooltips/icon_bank.dds", 16, 16) .. "|r"
    instruction:SetText(string.format("Click %s <- %s to withdraw and %s -> %s to deposit items.",
        bag, bank, bag, bank))
end

local function SizeActionColumns(entryCount)
    local maximum = 0
    for index = 1, entryCount do
        for _, direction in ipairs(DIRECTIONS) do
            local tile = GetControl(cards[index], direction)
            if not tile:IsHidden() then
                local text = GetControl(tile, "Text")
                text:SetWidth(0)
                maximum = math.max(maximum, text:GetTextWidth())
            end
        end
    end
    local width = math.max(85, math.ceil(maximum) + 73)
    local actionX = 400 - 2 * width - 6
    for index = 1, entryCount do
        local card = cards[index]
        GetControl(card, "Name"):SetWidth(actionX - 40)
        local reason = GetControl(card, "Reason")
        reason:ClearAnchors()
        reason:SetAnchor(TOPLEFT, card, TOPLEFT, actionX, 3)
        reason:SetWidth(2 * width + 6)
        for _, direction in ipairs(DIRECTIONS) do
            local tile = GetControl(card, direction)
            tile:ClearAnchors()
            tile:SetAnchor(TOPLEFT, card, TOPLEFT,
                direction == "Deposit" and actionX or 400 - width, 3)
            tile:SetWidth(width)
            GetControl(tile, "Text"):SetWidth(width - 73)
        end
    end
end

local function GetRepresentativeIcon(deposits, withdrawals)
    local bestIcon, bestLink, bestQuality
    for _, candidates in ipairs({ deposits, withdrawals }) do
        for _, candidate in ipairs(candidates) do
            local link = GetItemLink(candidate.sourceBag, candidate.sourceSlot)
            if link and link ~= "" then
                local icon = GetItemLinkIcon(link)
                if icon and icon ~= "" then
                    local quality = GetItemLinkQuality(link) or 0
                    if bestQuality == nil or quality > bestQuality
                        or quality == bestQuality and link < bestLink then
                        bestIcon, bestLink, bestQuality = icon, link, quality
                    end
                end
            end
        end
    end
    return zo_iconFormat(bestIcon or "EsoUI/Art/Tooltips/icon_bag.dds", 20, 20)
end

local function GetGroupIcon(rule, deposits, withdrawals)
    local markerId = rule.markerConditions and rule.markerConditions.include[1]
    if not rule.markerConditions and rule.isFCOGroup then markerId = rule.markerId end
    if markerId then
        local icon, reason = this.FCOItemSaver.GetMarkerIcon(markerId)
        if icon then return icon end
        return GetRepresentativeIcon(deposits, withdrawals), not rule.inactiveReason and reason or nil
    end
    return GetRepresentativeIcon(deposits, withdrawals)
end

local function SameContext(a, b)
    return a ~= nil and b ~= nil and a.key == b.key and a.bagId == b.bagId
end

local function InvalidateRefresh()
    generation = generation + 1
    pendingRefresh = nil
end

local function HidePanel()
    ClearHoveredTooltip()
    InvalidateRefresh()
    displayedContext = nil
    displayedProfile, displayedRules = nil, nil
    panel:SetHidden(true)
    this.PanelLayout.UpdateContext()
end

local function CancelStorageWork(reason)
    this.CancelGroupItemTransfers(reason)
    this.CancelSharedTransferWork()
end

local function RemoveStrip()
    if stripAdded then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(this.itemTransfersKeybindGroup)
        stripAdded = false
    end
end

local function SortRows(result)
    table.sort(result, function(a, b)
        local emptyA = a.deposit == 0 and a.withdraw == 0
        local emptyB = b.deposit == 0 and b.withdraw == 0
        if emptyA ~= emptyB then return not emptyA end
        local nameA, nameB = string.lower(a.name), string.lower(b.name)
        if nameA ~= nameB then return nameA < nameB end
        return (a.key or "") < (b.key or "")
    end)
end

local function BuildRows(context, contents)
    local profile, result = this.GetSettingsProfile(), {}
    local rules = this.GetRuntimeRules()
    local iconWarning
    for key, rule in pairs(rules) do
        if rule.transferEnabled and not rule.isVirtual and key ~= "miscellaneous" then
            local entry = { key = key, name = rule.displayName, reason = rule.inactiveReason }
            local deposits, withdrawals = {}, {}
            if not entry.reason then
                entry.deposit, entry.withdraw = 0, 0
                if contents then
                    for _, item in ipairs(contents) do
                        for _, direction in ipairs({ "deposit", "withdraw" }) do
                            local candidate = this.GetGroupTransferSlotCandidate(profile, key, direction, context, item)
                            if candidate then
                                local list = direction == "deposit" and deposits or withdrawals
                                list[#list + 1] = candidate
                                entry[direction] = entry[direction] + candidate.count
                            end
                        end
                    end
                else
                    deposits, entry.deposit = this.CollectGroupTransferCandidates(profile, key, "deposit", context)
                    withdrawals, entry.withdraw = this.CollectGroupTransferCandidates(profile, key, "withdraw", context)
                end
            else
                entry.deposit, entry.withdraw = 0, 0
            end
            entry.deposits, entry.withdrawals = deposits, withdrawals
            local reason
            entry.icon, reason = GetGroupIcon(rule, deposits, withdrawals)
            iconWarning = iconWarning or reason
            result[#result + 1] = entry
        end
    end
    SortRows(result)
    return result, profile, rules, iconWarning
end

local function OptimisticRows(progress)
    local result = {}
    for _, original in ipairs(cachedRows) do
        local entry = {}
        for key, value in pairs(original) do entry[key] = value end
        local source = progress.direction
        local target = source == "deposit" and "withdraw" or "deposit"
        local candidates = source == "deposit" and original.deposits or original.withdrawals
        for _, attempted in ipairs(progress.candidates) do
            if attempted.attempted then
                for _, candidate in ipairs(candidates) do
                    if candidate.sourceBag == attempted.sourceBag and candidate.sourceSlot == attempted.sourceSlot then
                        local count = math.min(candidate.count, attempted.count)
                        entry[source] = entry[source] - count
                        entry[target] = entry[target] + count
                        break
                    end
                end
            end
        end
        result[#result + 1] = entry
    end
    SortRows(result)
    return result
end

local function UpdateStatus(progress, shared)
    status:SetHidden(not progress and not shared)
    instruction:SetHidden(progress ~= nil or shared ~= nil)
    if progress then
        local percent = progress.totalCount > 0
            and math.floor(progress.attemptedCount * 100 / progress.totalCount) or 0
        status:SetText(string.format("Transferring %d / %d items (%d%%)",
            progress.attemptedCount, progress.totalCount, percent))
    elseif shared then
        local percent = shared.totalCount > 0
            and math.floor(shared.attemptedCount * 100 / shared.totalCount) or 0
        status:SetText(string.format("Auto-merging %d / %d items (%d%%)",
            shared.attemptedCount, shared.totalCount, percent))
    else
        status:SetText("")
    end
end

local function UpdateResult(result)
    resultLabel:SetHidden(result == nil)
    if not result then
        resultLabel:SetText("")
        resultDetails:SetText("")
        resultDetails:SetHidden(true)
        return
    end
    local bag = "|c66BFFF" .. zo_iconFormatInheritColor("EsoUI/Art/Tooltips/icon_bag.dds", 20, 20) .. "|r"
    local bank = "|cFFD166" .. zo_iconFormatInheritColor("EsoUI/Art/Tooltips/icon_bank.dds", 20, 20) .. "|r"
    local source, target = bag, bank
    if result.direction == "withdraw" then source, target = bank, bag end
    resultLabel:SetText(string.format("%d %s transferred: %s -> %s", result.transferredCount,
        result.transferredCount == 1 and "item" or "items", source, target))
    local details = {}
    if result.failedCount > 0 then details[#details + 1] = "Failed: " .. result.failedCount end
    if result.unconfirmedCount > 0 then details[#details + 1] = "Unconfirmed: " .. result.unconfirmedCount end
    if result.notAttemptedCount > 0 then details[#details + 1] = "Not attempted: " .. result.notAttemptedCount end
    resultDetails:SetText(table.concat(details, "  "))
    resultDetails:SetHidden(#details == 0)
end

local function ConfigureTile(tile, count, entry, direction, profile, context, dimmed)
    if count == 0 and hoveredTile == tile then ClearHoveredTooltip() end
    tile:SetHidden(count == 0)
    tile:SetAlpha(dimmed and 0.45 or 1)
    GetControl(tile, "BG"):SetAlpha(0.65)
    for _, suffix in ipairs({ "Icon", "TargetIcon", "Arrow" }) do
        GetControl(tile, suffix):SetAlpha(1)
    end
    local text = GetControl(tile, "Text")
    text:SetAlpha(1)
    text:SetText(string.format("%d", count))
    local fill = GetControl(tile, "Fill")
    fill:SetAlpha(0.08)
    local function ShowTooltip()
        hoveredTile = tile
        InitializeTooltip(InformationTooltip, tile, TOP, 0, -5)
        local action = direction == "deposit" and "Deposit" or "Withdraw"
        InformationTooltip:AddLine(string.format("%s %d", action, count), "ZoFontGame", 1, 1, 1, 1)
    end
    tile:SetHandler("OnMouseEnter", function()
        fill:SetAlpha(0.22)
        ShowTooltip()
    end)
    tile:SetHandler("OnMouseExit", function()
        fill:SetAlpha(0.08)
        if hoveredTile == tile then ClearHoveredTooltip() end
    end)
    tile:SetHandler("OnEffectivelyHidden", function()
        if hoveredTile == tile then ClearHoveredTooltip() end
    end)
    if hoveredTile == tile then ShowTooltip() end
    tile:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then fill:SetAlpha(0.35) end
    end)
    tile:SetHandler("OnMouseUp", function(_, button, upInside)
        fill:SetAlpha(upInside and 0.22 or 0.08)
        if button ~= MOUSE_BUTTON_INDEX_LEFT or not upInside then return end
        if panel:IsHidden() or not SameContext(context, this.GetItemTransferContext())
            or profile ~= this.GetSettingsProfile() then
            LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Storage or profile changed; reopen Quick Transfers.")
            return
        end
        if this.IsGroupItemTransferRunning() or this.IsSharedTransferWorkRunning() then
            LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Another transfer is already in progress.")
            return
        end
        this.RefreshItemTransfersPanel()
        this.QueueGroupItemTransfers(profile, entry.key, direction, context)
        this.RefreshItemTransfersPanel()
    end)
end

function this.RefreshItemTransfersPanel(contents)
    if panel:IsHidden() then return end
    local context = this.GetItemTransferContext()
    if not SameContext(displayedContext, context) then
        HidePanel()
        CancelStorageWork("Storage changed")
        visitContext = context and { key = context.key, bagId = context.bagId } or nil
        return
    end
    local progress = this.GetGroupItemTransferProgress()
    local entries, profile, rules
    if progress then
        entries, profile, rules = OptimisticRows(progress), cachedProfile, cachedRules
    else
        local iconWarning
        entries, profile, rules, iconWarning = BuildRows(context, contents)
        if iconWarning and iconWarning ~= lastIconWarning then
            LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Quick Transfers: " .. iconWarning)
        end
        lastIconWarning = iconWarning
        cachedRows, cachedProfile, cachedRules = entries, profile, rules
        if contents then
            InvalidateRefresh()
            wasRunning = false
        end
    end
    local shared = this.GetSharedItemTransferProgress()
    local busy = this.IsGroupItemTransferRunning() or shared
    local offset, previousEmpty = 0, true
    for index, entry in ipairs(entries) do
        local card = cards[index]
        if not card then
            card = CreateControlFromVirtual("InventoryCompanion_ItemTransferCard", rows,
                "InventoryCompanion_ItemTransferCard", index)
            cards[index] = card
        end
        local empty = entry.deposit == 0 and entry.withdraw == 0
        if empty and not previousEmpty then offset = offset + SECTION_GAP end
        card:SetHidden(false)
        card:ClearAnchors()
        card:SetAnchor(TOPLEFT, rows, TOPLEFT, 0, offset)
        offset, previousEmpty = offset + ROW_HEIGHT, empty
        local name, reason = GetControl(card, "Name"), GetControl(card, "Reason")
        name:SetText(entry.name)
        name:SetAlpha(empty and 0.55 or 1)
        local icon = GetControl(card, "Icon")
        icon:SetText(entry.icon)
        icon:SetAlpha(empty and 0.55 or 1)
        reason:SetHidden(not empty)
        reason:SetText(entry.reason and ("Inactive: " .. entry.reason) or "No items to transfer")
        local active = progress and progress.profile == profile and progress.ruleKey == entry.key
        local dimmed = busy and not active
        ConfigureTile(GetControl(card, "Deposit"), entry.deposit, entry, "deposit", profile, context, dimmed)
        ConfigureTile(GetControl(card, "Withdraw"), entry.withdraw, entry, "withdraw", profile, context, dimmed)
    end
    for index = #entries + 1, #cards do cards[index]:SetHidden(true) end
    rows:SetHeight(math.max(1, offset))
    SizeActionColumns(#entries)
    UpdateActionColours()
    UpdateStatus(progress, shared)
    UpdateResult(this.GetLastItemTransferResult())
    ZO_Scroll_UpdateScrollBar(GetControl(panel, "Rows"))
    displayedProfile, displayedRules = profile, rules
end
this.Changes.SignUp("Transfers", function(contents) this.RefreshItemTransfersPanel(contents) end)

function this.RefreshItemTransferStatus()
    if panel:IsHidden() then return end
    UpdateStatus(this.GetGroupItemTransferProgress(), this.GetSharedItemTransferProgress())
    UpdateResult(this.GetLastItemTransferResult())
end
this.Changes.SignUp("TransferProgress", function() this.RefreshItemTransferStatus() end)

local function OpenItemTransfers(remember)
    local context = this.GetItemTransferContext()
    if not context then
        LibTimsUtilities.Messages.UserWarning(this.LibraryRegistration, "Quick Transfers is available only at a bank or house chest.")
        return false
    end
    if visitContext and not SameContext(visitContext, context) then
        HidePanel()
        CancelStorageWork("Storage changed")
    end
    visitContext = { key = context.key, bagId = context.bagId }
    displayedContext = { key = context.key, bagId = context.bagId }
    if remember then this.character.itemTransfersPanelOpen[context.key] = true end
    panel:SetHidden(false)
    panel:SetDrawLevel(100)
    this.RefreshItemTransfersPanel()
    this.PanelLayout.UpdateContext()
    return true
end

function this.OpenItemTransfers()
    return OpenItemTransfers(true)
end

function this.ShowAutomaticItemTransfers()
    return OpenItemTransfers(false)
end

local function ScheduleRefresh()
    local context = this.GetItemTransferContext()
    if visitContext and not SameContext(visitContext, context) then
        HidePanel()
        CancelStorageWork("Storage changed")
        visitContext = context and { key = context.key, bagId = context.bagId } or nil
        return
    end
    if panel:IsHidden() or pendingRefresh or this.IsGroupItemTransferRunning()
        or this.IsSharedTransferWorkRunning() then return end
    if not SameContext(displayedContext, context) then
        HidePanel()
        CancelStorageWork("Storage changed")
        return
    end
    local token = generation
    pendingRefresh = token
    zo_callLater(function()
        if pendingRefresh ~= token or generation ~= token then return end
        pendingRefresh = nil
        if not panel:IsHidden() and SameContext(context, displayedContext) then
            local current = this.GetItemTransferContext()
            if not SameContext(context, current) then
                HidePanel()
                CancelStorageWork("Storage changed")
                visitContext = current and { key = current.key, bagId = current.bagId } or nil
            elseif not this.IsGroupItemTransferRunning() and not this.IsSharedTransferWorkRunning() then
                this.RefreshItemTransfersPanel()
            end
        end
    end, 100)
end

local function StorageClosed()
    HidePanel()
    CancelStorageWork("Storage closed")
    visitContext = nil
    activeScene = nil
    RemoveStrip()
end

local function SceneState(key, _, newState)
    if newState == SCENE_SHOWN then
        local context = this.GetItemTransferContext()
        if not context or context.key ~= key then return end
        if visitContext and not SameContext(visitContext, context) then
            HidePanel()
            CancelStorageWork("Storage changed")
        end
        visitContext = { key = context.key, bagId = context.bagId }
        activeScene = key
        if not stripAdded then
            KEYBIND_STRIP:AddKeybindButtonGroup(this.itemTransfersKeybindGroup)
            stripAdded = true
        end
        if this.character.itemTransfersPanelOpen[key] then this.OpenItemTransfers() end
    elseif newState == SCENE_HIDING and activeScene == key then
        StorageClosed()
    end
end

function this.GetItemTransferDiagnosticLines()
    local lines = {}
    local context = this.GetItemTransferContext()
    lines[#lines + 1] = "[InventoryCompanion] Quick Transfers: context=" .. (context and (context.key .. ":" .. tostring(context.bagId)) or "none")
        .. ", scene=" .. tostring(activeScene) .. ", panel=" .. (panel:IsHidden() and "hidden" or "open")
        .. ", remembered bank=" .. tostring(this.character.itemTransfersPanelOpen.bank)
        .. ", houseBank=" .. tostring(this.character.itemTransfersPanelOpen.houseBank)
    if context then
        local progress = this.GetGroupItemTransferProgress()
        local entries, profile, rules, iconWarning
        if progress then
            entries = OptimisticRows(progress)
        else
            entries, profile, rules, iconWarning = BuildRows(context)
        end
        for _, entry in ipairs(entries) do
            lines[#lines + 1] = string.format("[InventoryCompanion] %s: deposit=%d withdraw=%d%s", entry.name,
                entry.deposit, entry.withdraw, entry.reason and (" inactive=" .. entry.reason) or "")
        end
        if iconWarning then
            lines[#lines + 1] = "[InventoryCompanion] Quick Transfers warning: " .. iconWarning
        end
    end
    local progress = this.GetGroupItemTransferProgress()
    lines[#lines + 1] = "[InventoryCompanion] Quick Transfers operation: running=" .. tostring(this.IsGroupItemTransferRunning())
        .. ", shared=" .. tostring(this.IsSharedTransferWorkRunning())
        .. (progress and string.format(", attempted=%d total=%d",
            progress.attemptedCount, progress.totalCount) or "")
    return lines
end

function this.ReportItemTransferDiagnostics()
    for _, line in ipairs(this.GetItemTransferDiagnosticLines()) do d(line) end
end

function this.InitializeItemTransfersPanel()
    if initialized then return end
    initialized = true
    panel = InventoryCompanion_ItemTransfersPanel
    rows = GetControl(GetControl(GetControl(panel, "Rows"), "Scroll"), "Child")
    status = GetControl(panel, "Status")
    instruction = GetControl(panel, "Instruction")
    resultLabel = GetControl(panel, "Result")
    resultDetails = GetControl(panel, "ResultDetails")
    instruction:SetMaxLineCount(1)
    this.PanelLayout.RegisterItemTransfersPanel(panel)
    GetControl(panel, "Manage"):SetHandler("OnClicked", function() this.OpenEditGroupsPanel() end)
    GetControl(panel, "Close"):SetHandler("OnClicked", function()
        if displayedContext then this.character.itemTransfersPanelOpen[displayedContext.key] = false end
        HidePanel()
    end)
    this.itemTransfersKeybindGroup = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        { name = "Quick Transfers...", keybind = "InventoryCompanion_Deposit_Crafted_Items",
            callback = this.OpenItemTransfers },
    }
    for _, key in ipairs({ "bank", "houseBank" }) do
        local sceneKey = key
        local scene = SCENE_MANAGER:GetScene(sceneKey)
        if scene then
            scene:RegisterCallback("StateChange", function(oldState, newState) SceneState(sceneKey, oldState, newState) end)
        else
            d("[InventoryCompanion] Quick Transfers: storage scene unavailable: " .. key)
        end
    end
    EVENT_MANAGER:RegisterForEvent(eventName, EVENT_CLOSE_BANK, StorageClosed)
    local function OnSlotUpdated(_, bagId)
        this.NoteItemTransferInventoryUpdate(bagId)
        ScheduleRefresh()
    end
    for _, bagId in ipairs(TRANSFER_BAGS) do
        local bagEventName = eventName .. "_Bag" .. bagId
        EVENT_MANAGER:RegisterForEvent(bagEventName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnSlotUpdated)
        EVENT_MANAGER:AddFilterForEvent(bagEventName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
            REGISTER_FILTER_BAG_ID, bagId)
    end
    EVENT_MANAGER:RegisterForEvent(eventName, EVENT_INVENTORY_FULL_UPDATE, function()
        this.NoteItemTransferInventoryUpdate(nil)
        ScheduleRefresh()
    end)
    EVENT_MANAGER:RegisterForUpdate(eventName, 250, function()
        local running = this.IsGroupItemTransferRunning() or this.IsSharedTransferWorkRunning()
        local changed = false
        if not panel:IsHidden() then
            this.PanelLayout.UpdateContext()
            local profile, rules = this.GetSettingsProfile(), this.GetRuntimeRules()
            changed = profile ~= displayedProfile or rules ~= displayedRules
        end
        if running or wasRunning or changed then ScheduleRefresh() end
        wasRunning = running
    end)
    SLASH_COMMANDS["/ictransferstatus"] = this.ReportItemTransferDiagnostics
end
