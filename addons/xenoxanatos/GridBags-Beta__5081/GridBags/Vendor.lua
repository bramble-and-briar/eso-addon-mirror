local GridBags = GridBags
GridBags.Vendor = {}
local V = GridBags.Vendor
local TIMER = "GridBagsVendorReceipt"
local COLS, ROWS, STEP = 9, 6, 52
local JUNK_PAGE_SIZE = 10
local SELL_BAG = BAG_BACKPACK

function V:Marks()
    local character = GetCurrentCharacterId()
    local all = self.owner.saved.vendorMarks
    all[character] = all[character] or {}
    return all[character]
end

function V:Read(slot)
    if GetItemId(SELL_BAG, slot) == 0 then return end
    local icon, qty, _, _, locked, _, _, quality, display = GetItemInfo(SELL_BAG, slot)
    local uid = Id64ToString(GetItemUniqueId(SELL_BAG, slot))
    if not uid or uid == "" or uid == "0" or (qty or 0) <= 0 then return end
    local link = GetItemLink(SELL_BAG, slot)
    if type(link) ~= "string" or link == "" then return end
    return { slot = slot, uid = uid, link = link, name = GetItemName(SELL_BAG, slot),
        icon = icon, qty = qty, price = GetItemSellValueWithBonuses(SELL_BAG, slot), quality = display or quality,
        locked = locked or IsItemPlayerLocked(SELL_BAG, slot), junk = IsItemJunk(SELL_BAG, slot) }
end

function V:IsMarked(item)
    return item and self:Marks()[item.uid] == item.link
end

function V:Blocked(item, priorQty)
    if item.locked then return "Item is locked.", "ITEM_LOCKED" end
    if IsItemStolen(SELL_BAG, item.slot) then return "Stolen items need a fence.", "ITEM_STOLEN" end
    if item.price <= 0 or (GetItemSellInformation and
        GetItemSellInformation(SELL_BAG, item.slot) == ITEM_SELL_INFORMATION_CANNOT_SELL) then
        return "This item cannot be sold here.", "VENDOR_UNSELLABLE"
    end
    if IsItemInArmory and IsItemInArmory(SELL_BAG, item.slot) then
        return "Item is used by an Armory build.", "VENDOR_ARMORY"
    end
    local routing = GridBags.Routing
    if routing.data then
        local source = routing.character
        local allocated = routing:Allocated(source, item)
        if allocated > 0 or routing:Protection(source, item.link).blocked then
            return "Item is protected or reserved for a delivery.", "SOURCE_PROTECTED"
        end
        local keep = routing:KeepFloor(source, item.link)
        if keep > 0 and routing:Total(routing:Scan(source), item.link) - item.qty - (priorQty or 0) < keep then
            return "Selling this stack would go below the protected quantity.", "KEEP_LIMIT"
        end
    end
end

function V:ToggleMark(slot, uid)
    local item = self:Read(slot)
    if not item or item.uid ~= uid then return end
    if self:IsMarked(item) then
        self:Marks()[uid] = nil
        if self.review and self.review.uid == uid then self.review = nil end
    else
        local reason = self:Blocked(item)
        if reason then d("GridBags: " .. reason); return end
        self:Marks()[uid] = item.link
    end
    self.owner:QueueRefresh()
    if self.open then self:Refresh() end
end

function V:AtMerchant()
    return self.open and self.owner.saved.enabled and not IsInGamepadPreferredMode()
        and GetInteractionType() == INTERACTION_VENDOR
        and STORE_WINDOW and STORE_WINDOW.windowMode == ZO_STORE_WINDOW_MODE_NORMAL
        and not (IsCurrentCampaignVengeanceRuleset and IsCurrentCampaignVengeanceRuleset())
end

function V:CanSell()
    return self:AtMerchant() and not self.aux and not self.pending and not self.stopped
end

function V:JunkItems()
    local items, excluded = {}, 0
    local proposed = {}
    for slot = 0, GetBagSize(SELL_BAG) - 1 do
        local item = self:Read(slot)
        if item and item.junk then
            if self:IsMarked(item) or self:Blocked(item, proposed[item.link]) then
                excluded = excluded + 1
            else
                items[#items + 1] = item
                proposed[item.link] = (proposed[item.link] or 0) + item.qty
            end
        end
    end
    return items, excluded
end

function V:OpenJunkReview()
    if not self:CanSell() or self.review or self.junkReview or self.junkBatch then return false end
    local items, excluded = self:JunkItems()
    if #items == 0 then
        self:Status(excluded > 0 and "Junk stacks are locked, reserved, marked for individual review, or otherwise ineligible."
            or "No junk stacks to sell.")
        return false
    end
    self.junkReview = { items = items, excluded = excluded, page = 1 }
    self:ClearHover()
    self.buy.search:LoseFocus()
    self.sell.search:LoseFocus()
    self:UpdateReview()
    return true
end

function V:ContinueMarkedAfterJunk()
    if not self.deferMarkedReview then return end
    self.deferMarkedReview = nil
    if next(self:Marks()) then self:Next() end
end

function V:CancelJunkReview()
    self.junkReview = nil
    self:UpdateReview()
    self:ContinueMarkedAfterJunk()
end

function V:ConfirmJunk()
    local review = self.junkReview
    if not review or not self:CanSell() or self.review then return end
    local items, excluded = self:JunkItems()
    local unchanged = #items == #review.items
    if unchanged then
        for index, old in ipairs(review.items) do
            local live = items[index]
            if live.slot ~= old.slot or live.uid ~= old.uid or live.link ~= old.link
                or live.qty ~= old.qty or live.price ~= old.price then unchanged = false; break end
        end
    end
    if not unchanged then
        review.items, review.excluded, review.page = items, excluded, 1
        review.changed = true
        self:UpdateReview()
        return
    end
    if #items == 0 then return end
    self.junkReview = nil
    self.junkBatch = { items = items, index = 1, sold = 0, units = 0, gold = 0 }
    self:UpdateReview()
    self:NextJunk()
end

function V:FinishJunk(reason)
    local batch = self.junkBatch
    if not batch then return end
    self.junkBatch = nil
    local summary = string.format("Junk sold: %d/%d stacks, %d items, %d gold.",
        batch.sold, #batch.items, batch.units, batch.gold)
    if reason then summary = summary .. " " .. reason end
    GridBags.Activity:Append({ kind = "vendor", outcome = reason and "review" or "success",
        code = reason and "VENDOR_JUNK_STOPPED" or "VENDOR_JUNK_DONE", reason = summary })
    self:Status(summary)
    self:UpdateReview()
    if not reason then self:ContinueMarkedAfterJunk() end
end

function V:NextJunk()
    local batch = self.junkBatch
    if not batch then return end
    if not self:CanSell() then self:FinishJunk("Merchant session changed."); return end
    local item = batch.items[batch.index]
    if item then self:Request(item, "junk") else self:FinishJunk() end
end

local function LinkPayload(link)
    return type(link) == "string" and (link:match("|H%d+:([^|]+)|h") or link)
end

function V:BuybackMatches(item)
    local count = 0
    if GetNumBuybackItems and GetBuybackItemInfo and GetBuybackItemLink then
        local expected = LinkPayload(item.link)
        for index = 1, GetNumBuybackItems() do
            local _, _, qty = GetBuybackItemInfo(index)
            if qty == item.qty and LinkPayload(GetBuybackItemLink(index)) == expected then count = count + 1 end
        end
    end
    return count
end

function V:Log(item, outcome, code, reason)
    GridBags.Activity:Append({ kind = "vendor", item = item.name, quantity = item.qty,
        amount = item.qty * item.price, source = GetCurrentCharacterId(),
        outcome = outcome, code = code, reason = reason })
end

function V:Status(text)
    self.message:SetText(text or "")
end

function V:Match(expected)
    local live = self:Read(expected.slot)
    if not live or live.uid ~= expected.uid or live.link ~= expected.link
        or live.qty ~= expected.qty or live.price ~= expected.price then
        return nil, "Stack or price changed. Review it again.", "VENDOR_CHANGED"
    end
    local reason, code = self:Blocked(live)
    if reason then return nil, reason, code end
    return live
end

function V:Select(item)
    if not self:CanSell() or self.review or self.junkReview or self.junkBatch then return end
    local live, reason, code = self:Match(item)
    if not live then self:Status(reason); self:Log(item, "skipped", code, reason); return end
    if self:IsMarked(live) then
        if self.skipped[live.uid] then self:Status("Marked stack skipped for this visit."); return end
        self.review = live
        self:ClearHover()
        self:UpdateReview()
    else
        self:Request(live, false)
    end
end

function V:Request(expected, confirmed)
    local junk = confirmed == "junk"
    if not self:CanSell() or self.junkReview or (self.review and not confirmed) then return end
    if junk then
        if not self.junkBatch or self.junkBatch.items[self.junkBatch.index] ~= expected then return end
    elseif self.junkBatch then return end
    local live, reason, code = self:Match(expected)
    if not live then
        self.review = nil; self:UpdateReview()
        self:Status(reason); self:Log(expected, "skipped", code, reason)
        if junk then self:FinishJunk(reason) end
        return
    end
    local marked = self:IsMarked(live)
    if junk then
        if marked or not live.junk then self:FinishJunk("A remaining stack changed its sale mark or Junk flag."); return end
    elseif (marked and (not confirmed or self.review ~= expected)) or (confirmed and not marked) then return end
    self.review = nil; self:UpdateReview()
    local api = "SellInventoryItem"
    if not SellInventoryItem or (IsPrivateFunction and IsPrivateFunction(api)) then
        self:Status("ESO does not expose the sale action to addons.")
        self:Log(live, "failed", "VENDOR_UNAVAILABLE", "ESO sale action unavailable.")
        if junk then self:FinishJunk("ESO sale action unavailable.") end
        return
    end
    self.pending = live
    live.buybackBefore = self:BuybackMatches(live)
    live.junkBatch = junk
    live.sentAt = GetFrameTimeSeconds()
    self:UpdateReview()
    self:ClearHover()
    self:Log(live, "requested", "VENDOR_REQUESTED", "Sale requested. Waiting for an ESO receipt.")
    self:Status("Waiting for sale receipt...")
    EVENT_MANAGER:RegisterForUpdate(TIMER, 100, function() self:Observe() end)
    local ok, accepted
    if IsProtectedFunction and IsProtectedFunction(api) then
        ok, accepted = pcall(CallSecureProtected, api, BAG_BACKPACK, live.slot, live.qty)
    else
        ok, accepted = pcall(SellInventoryItem, BAG_BACKPACK, live.slot, live.qty)
    end
    if self.pending and (not ok or accepted == false) then self:Uncertain("ESO rejected the sale call.") end
end

function V:Observe()
    local item = self.pending
    if not item then return end
    local live = self:Read(item.slot)
    local newBuyback = self:BuybackMatches(item) > item.buybackBefore
    local gone = not live or live.uid ~= item.uid
    if gone then
        -- A moved rather than sold stack may still be present at another backpack slot.
        for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
            local candidate = self:Read(slot)
            if candidate and candidate.uid == item.uid then gone = false; break end
        end
    end
    if gone and (item.receipt or newBuyback) then
        self:Marks()[item.uid] = nil
        self.pending = nil
        EVENT_MANAGER:UnregisterForUpdate(TIMER)
        self:Log(item, "success", "VENDOR_SOLD", item.receipt and "Sale verified by ESO receipt and backpack change."
            or "Sale verified by a new matching Buyback entry and backpack change.")
        self:Status(string.format("Sold %s x%d for %d gold.", item.name, item.qty, item.qty * item.price))
        self:Refresh()
        if item.junkBatch and self.junkBatch then
            local batch = self.junkBatch
            batch.sold, batch.units, batch.gold = batch.sold + 1, batch.units + item.qty, batch.gold + item.qty * item.price
            batch.index = batch.index + 1
            self:NextJunk()
        elseif self.reviewing then self:Next() end
    elseif GetFrameTimeSeconds() - item.sentAt >= 4 then
        local evidence = string.format("Stack gone: %s. Receipt: %s. New Buyback entry: %s.",
            gone and "yes" or "no", item.receipt and "matched" or item.receiptMismatch or "none",
            newBuyback and "yes" or "no")
        self:Uncertain("Could not verify the sale. Check your backpack and Buyback. " .. evidence)
    end
end

function V:Receipt(name, qty, gold)
    local item = self.pending
    if not item then return end
    local expectedGold = item.qty * item.price
    local nameMatches = type(name) == "string" and
        (name == item.name or zo_strformat(SI_TOOLTIP_ITEM_NAME, name) == zo_strformat(SI_TOOLTIP_ITEM_NAME, item.name))
    if not nameMatches or qty ~= item.qty or gold ~= expectedGold then
        item.receiptMismatch = string.format("name %s, quantity %s (expected %d), gold %s (expected %d)",
            nameMatches and "matched" or "did not match", type(qty) == "number" and tostring(qty) or "unavailable",
            item.qty, type(gold) == "number" and tostring(gold) or "unavailable", expectedGold)
        return
    end
    item.receipt = true
    self:Observe()
end

function V:Uncertain(reason)
    local item = self.pending
    if not item then return end
    self.pending, self.reviewing, self.stopped = nil, false, true
    EVENT_MANAGER:UnregisterForUpdate(TIMER)
    self:Log(item, "review", "VENDOR_UNCERTAIN", reason)
    self:Status(reason)
    if self.junkBatch then self:FinishJunk(reason) end
    self:UpdateReview()
end

function V:Next()
    if not self:CanSell() or self.review or self.junkReview or self.junkBatch then return end
    self.reviewing = true
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local item = self:Read(slot)
        if self:IsMarked(item) and not self.skipped[item.uid] then
            local reason, code = self:Blocked(item)
            if not reason then self:Select(item); return end
            self.skipped[item.uid] = true
            self:Log(item, "waiting", code, reason)
        end
    end
    self.reviewing = false
    self:Status("No eligible marked stacks. See the log for skipped items.")
end

function V:ResolveReview(action)
    local item = self.review
    if not item then return end
    if action == "sell" then self:Request(item, true); return end
    self.review = nil
    if action == "stop" then
        self.reviewing = false
    elseif action == "remove" then
        if self:IsMarked(item) then self:Marks()[item.uid] = nil end
        self:Log(item, "skipped", "VENDOR_UNMARKED", "Sale mark removed.")
    else
        self.skipped[item.uid] = true
        self:Log(item, "skipped", "VENDOR_SKIPPED", "Skipped for this merchant visit.")
    end
    self:Refresh()
    if self.reviewing then self:Next() end
end

function V:ClearHover()
    if self.hover then ClearTooltip(ItemTooltip) end
    self.hover = nil
    if self.sellKeyAdded then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(self.sellKey)
        self.sellKeyAdded = false
    end
end

function V:HideNative(control)
    if not control then return end
    if self.hidden[control] == nil then self.hidden[control] = control:IsHidden() end
    control:SetHidden(true)
end

function V:RestoreNative()
    for control, wasHidden in pairs(self.hidden) do control:SetHidden(wasHidden) end
    self.hidden = {}
end

function V:GuardBulkSale(enabled)
    if enabled and not self.bulk then
        for _, entry in ipairs(STORE_WINDOW.keybindStripDescriptor or {}) do
            if entry.keybind == "UI_SHORTCUT_NEGATIVE" then
                self.bulk = { entry = entry, visible = entry.visible, callback = entry.callback }
                entry.visible = function()
                    return self.hasJunk and self:CanSell() and not self.review and not self.junkReview and not self.junkBatch
                end
                entry.callback = function() self:OpenJunkReview() end
                KEYBIND_STRIP:UpdateKeybindButtonGroup(STORE_WINDOW.keybindStripDescriptor)
                break
            end
        end
    elseif not enabled and self.bulk then
        local old = self.bulk
        old.entry.visible, old.entry.callback = old.visible, old.callback
        self.bulk = nil
        KEYBIND_STRIP:UpdateKeybindButtonGroup(STORE_WINDOW.keybindStripDescriptor)
    end
end

function V:Auxiliary(mode)
    if not self:AtMerchant() or self.pending or self.junkReview or self.junkBatch then return end
    self.review, self.reviewing = nil, false
    self:UpdateReview()
    self:ClearHover()
    self:RestoreNative()
    self.aux = mode
    STORE_WINDOW.modeBar:SelectFragment(mode or (IsStoreEmpty() and SI_STORE_MODE_SELL or SI_STORE_MODE_BUY))
    self:Refresh()
end

function V:ToggleJunk(expected)
    if not self:AtMerchant() or self.review or self.pending or self.junkReview or self.junkBatch then return end
    local item = self:Read(expected.slot)
    if not item or item.uid ~= expected.uid or item.link ~= expected.link or item.locked
        or not CanItemBeMarkedAsJunk or not CanItemBeMarkedAsJunk(SELL_BAG, item.slot) then return end
    local api = "SetItemIsJunk"
    if not SetItemIsJunk or (IsPrivateFunction and IsPrivateFunction(api)) then return end
    if IsProtectedFunction and IsProtectedFunction(api) then
        CallSecureProtected(api, SELL_BAG, item.slot, not item.junk)
    else
        SetItemIsJunk(SELL_BAG, item.slot, not item.junk)
    end
    self:Refresh()
end

local function Price(data)
    local parts = {}
    if data.stackBuyPrice > 0 then parts[#parts + 1] = tostring(data.stackBuyPrice) .. "g" end
    for i = 1, 2 do
        local amount = data["stackBuyPriceCurrency" .. i]
        local kind = data["currencyType" .. i]
        if amount and amount > 0 then
            local label = GetCurrencyName and kind and GetCurrencyName(kind, amount == 1, false)
            parts[#parts + 1] = tostring(amount) .. (label and (" " .. label) or "")
        end
    end
    return #parts > 0 and table.concat(parts, " + ") or "0g"
end

function V:Cell(panel, index)
    local w = WINDOW_MANAGER
    local row
    local cell
    if panel.buy then
        row = w:CreateControlFromVirtual("GridBagsVendorBuyRow" .. index, panel.control, "ZO_StoreEntrySlot")
        cell = row:GetNamedChild("Button")
        cell.row = row
        row:SetMouseEnabled(false)
        if ZO_PostHookHandler then
            ZO_PostHookHandler(cell, "OnMouseEnter", function(c)
                if c.item and ItemTooltip:GetOwner() == c then ItemTooltip:AddLine(Price(c.item)) end
            end)
        end
    else
        cell = w:CreateControl(nil, panel.control, CT_BUTTON)
        cell.row = cell
        cell:SetHandler("OnMouseEnter", function(c)
            if not c.item then return end
            InitializeTooltip(ItemTooltip, c, TOPRIGHT, 0, 0, TOPLEFT)
            ItemTooltip:SetLink(c.item.link)
            ItemTooltip:AddLine(string.format("%d gold each | %d gold per stack", c.item.price, c.item.qty * c.item.price))
            local reason = self:Blocked(c.item)
            if reason then ItemTooltip:AddLine(reason)
            elseif self:IsMarked(c.item) then ItemTooltip:AddLine("Marked for review") end
            self.hover = c
            if not reason and self:CanSell() and not self.review and not self.junkReview and not self.junkBatch and not self.sellKeyAdded then
                KEYBIND_STRIP:AddKeybindButtonGroup(self.sellKey)
                self.sellKeyAdded = true
            end
        end)
        cell:SetHandler("OnMouseExit", function() self:ClearHover(); ClearTooltip(ItemTooltip) end)
        cell:SetHandler("OnMouseDoubleClick", function(c, button)
            if button == MOUSE_BUTTON_INDEX_LEFT and c.item then self:Select(c.item) end
        end)
        cell:SetHandler("OnClicked", function(c, button)
            if button ~= MOUSE_BUTTON_INDEX_RIGHT or not c.item or self.review or self.pending or self.junkReview or self.junkBatch then return end
            local item = c.item
            ClearMenu()
            AddMenuItem(self:IsMarked(item) and "Remove sale mark" or "Mark for vendor sale",
                function() self:ToggleMark(item.slot, item.uid) end)
            if not item.locked and CanItemBeMarkedAsJunk and CanItemBeMarkedAsJunk(SELL_BAG, item.slot) then
                AddMenuItem(item.junk and "Remove ESO Junk flag" or "Mark as Junk", function() self:ToggleJunk(item) end)
            end
            ShowMenu(c)
        end)
        cell:SetMouseEnabled(true)
        cell:EnableMouseButton(MOUSE_BUTTON_INDEX_RIGHT, true)
        cell.icon = w:CreateControl(nil, cell, CT_TEXTURE)
        cell.icon:SetAnchorFill(cell)
        cell.icon:SetMouseEnabled(false)
        cell.badge = self.Label(cell, "", 2, 1, "ZoFontGameSmall")
        cell.badge:SetDrawLayer(DL_OVERLAY)
        cell.badge:SetMouseEnabled(false)
        cell.padlock = w:CreateControl(nil, cell, CT_TEXTURE)
        cell.padlock:SetTexture(ZO_KEYBOARD_LOCKED_ICON or "EsoUI/Art/Inventory/inventory_locked_set_piece_icon.dds")
        cell.padlock:SetDimensions(15, 15)
        cell.padlock:SetAnchor(TOPRIGHT, cell, TOPRIGHT, -2, 2)
        cell.padlock:SetDrawLayer(DL_OVERLAY)
        cell.padlock:SetMouseEnabled(false)
    end
    cell.row:ClearAnchors()
    cell.row:SetAnchor(TOPLEFT, panel.control, TOPLEFT, ((index - 1) % COLS) * STEP, 69 + math.floor((index - 1) / COLS) * STEP)
    cell.row:SetDimensions(46, 46)
    cell:SetDimensions(46, 46)
    cell:SetHandler("OnMouseWheel", function(_, delta) self:Scroll(panel, delta > 0 and -1 or 1) end)
    cell.frame = self.Backdrop(cell.row)
    cell.frame:SetDrawLayer(DL_BACKGROUND)
    cell.price = self.Label(cell, "", 1, 31, "ZoFontGameSmall")
    cell.price:SetDrawLayer(DL_OVERLAY)
    cell.price:SetMouseEnabled(false)
    return cell
end

function V:Scroll(panel, delta)
    panel.offset = math.max(0, math.min(panel.maxOffset or 0, panel.offset + delta))
    self:Refresh()
end

function V:Panel(title, x, buy)
    local control = WINDOW_MANAGER:CreateControl(nil, self.window, CT_CONTROL)
    control:SetAnchor(TOPLEFT, self.window, TOPLEFT, x, 54)
    control:SetDimensions(COLS * STEP, 427)
    control:SetMouseEnabled(true)
    local panel = { control = control, buy = buy, offset = 0, cells = {} }
    self.Label(control, title, 0, 0, "ZoFontWinH3")
    self.Label(control, "Search", 0, 37)
    panel.search = WINDOW_MANAGER:CreateControlFromVirtual(nil, control, "ZO_DefaultEditForBackdrop")
    panel.search:SetAnchor(TOPLEFT, control, TOPLEFT, 64, 35)
    panel.search:SetDimensions(215, 26)
    panel.search:SetHandler("OnTextChanged", function() panel.offset = 0; self:Refresh() end)
    panel.search:SetHandler("OnEscape", function(c) c:LoseFocus() end)
    panel.range = self.Label(control, "", 42, 390)
    self.Button(control, "<", 0, 385, 34, function() self:Scroll(panel, -ROWS) end)
    self.Button(control, ">", COLS * STEP - 34, 385, 34, function() self:Scroll(panel, ROWS) end)
    control:SetHandler("OnMouseWheel", function(_, delta) self:Scroll(panel, delta > 0 and -1 or 1) end)
    return panel
end

function V:Draw(panel, inventory)
    local query, items = zo_strlower(panel.search:GetText()), {}
    for _, item in ipairs(inventory) do
        if query == "" or zo_strlower(item.name):find(query, 1, true) then items[#items + 1] = item end
    end
    local size = COLS * ROWS
    panel.maxOffset = math.max(0, math.ceil(#items / COLS) - ROWS)
    panel.offset = math.min(panel.offset, panel.maxOffset)
    local first = panel.offset * COLS
    panel.range:SetText(string.format("%d-%d of %d", #items > 0 and first + 1 or 0, math.min(#items, first + size), #items))
    for i = 1, size do
        local cell, item = panel.cells[i], items[first + i]
        if item and not cell then cell = self:Cell(panel, i); panel.cells[i] = cell end
        if cell then
            cell.row:SetHidden(not item)
            cell.item = item
            if item then
                if panel.buy then
                    STORE_WINDOW:SetUpBuySlot(cell.row, item)
                    for _, name in ipairs({ "Name", "Status", "SellPriceText", "StatValue", "TraitInfo", "SellInformation", "ItemCondition" }) do
                        local child = cell.row:GetNamedChild(name)
                        if child then child:SetHidden(true) end
                    end
                    cell:ClearAnchors()
                    cell:SetAnchorFill(cell.row)
                    cell:SetDimensions(46, 46)
                    cell.price:SetText(Price(item):match("^%d+g$") or "Price...")
                else
                    cell.icon:SetTexture(item.icon)
                    cell.padlock:SetHidden(not item.locked)
                    cell.badge:SetText((self:IsMarked(item) and "S" or "") .. (item.junk and "J" or ""))
                    cell.price:SetText(tostring(item.qty) .. "x")
                end
                local red, green, blue = GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS, item.displayQuality or item.quality or 0)
                cell.frame:SetEdgeColor(red, green, blue, 1)
            end
        end
    end
end

function V:UpdateReview()
    local item = self.review
    self.reviewBox:SetHidden(not item)
    local junk = self.junkReview
    self.junkBox:SetHidden(not junk)
    for _, cell in ipairs(self.buy.cells) do
        cell:SetMouseEnabled(not item and not junk and not self.junkBatch and not self.pending)
    end
    if item then
        self.reviewText:SetText(string.format("%s  x%d\n%d gold each | %d gold total", item.name, item.qty, item.price, item.qty * item.price))
    end
    if junk then
        local units, gold = 0, 0
        for _, stack in ipairs(junk.items) do
            units, gold = units + stack.qty, gold + stack.qty * stack.price
        end
        local pages = math.max(1, math.ceil(#junk.items / JUNK_PAGE_SIZE))
        junk.page = math.max(1, math.min(pages, junk.page))
        self.junkSummary:SetText(string.format("%d stacks | %d items | %d gold%s",
            #junk.items, units, gold, junk.excluded > 0 and (" | " .. junk.excluded .. " excluded") or ""))
        self.junkNotice:SetText(junk.changed and "The batch changed. Check the updated list before confirming." or
            "GridBags sale marks still require individual review.")
        self.junkPage:SetText(string.format("Page %d / %d", junk.page, pages))
        self.junkPrevious:SetEnabled(junk.page > 1)
        self.junkNext:SetEnabled(junk.page < pages)
        self.junkConfirm:SetEnabled(#junk.items > 0)
        for i, row in ipairs(self.junkRows) do
            local stack = junk.items[(junk.page - 1) * JUNK_PAGE_SIZE + i]
            row.name:SetText(stack and stack.name or "")
            row.amount:SetText(stack and string.format("x%d | %d gold", stack.qty, stack.qty * stack.price) or "")
        end
    end
    if self.bulk then KEYBIND_STRIP:UpdateKeybindButtonGroup(STORE_WINDOW.keybindStripDescriptor) end
end

function V:Refresh()
    if not self:AtMerchant() then
        if self.open then
            self:ClearHover()
            self:GuardBulkSale(false)
            self:RestoreNative()
            self.review, self.reviewing, self.aux, self.junkReview, self.deferMarkedReview = nil, false, nil, nil, nil
            self:UpdateReview()
            self.window:SetHidden(true)
            self.returnWindow:SetHidden(true)
        end
        return
    end
    self:GuardBulkSale(true)
    self:HideNative(ZO_StoreWindowMenu)
    self.window:SetHidden(self.aux ~= nil)
    self.returnWindow:SetHidden(self.aux == nil)
    if self.aux then return end
    self:HideNative(ZO_StoreWindow)
    self:HideNative(ZO_PlayerInventory)
    self:ClearHover()
    local items, marked = {}, 0
    self.hasJunk = false
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local item = self:Read(slot)
        if item then
            items[#items + 1] = item
            if self:IsMarked(item) then marked = marked + 1 end
            if item.junk then self.hasJunk = true end
        end
    end
    self:Draw(self.buy, ZO_StoreManager_GetStoreItems())
    self:Draw(self.sell, items)
    self.markedButton:SetText(string.format("Review marked (%d)", marked))
    self.repairButton:SetHidden(not CanStoreRepair())
    self:UpdateReview()
    local hovered = WINDOW_MANAGER:GetMouseOverControl()
    if hovered and hovered.padlock and hovered.item and hovered.icon and hovered.badge then
        hovered:GetHandler("OnMouseEnter")(hovered)
    end
end

function V:Close()
    if self.pending then self:Uncertain("Merchant closed before the sale could be verified.") end
    if self.junkBatch then self:FinishJunk("Merchant window closed.") end
    self:ClearHover()
    self:GuardBulkSale(false)
    self:RestoreNative()
    self.open, self.aux, self.review, self.reviewing = false, nil, nil, false
    self.junkReview, self.deferMarkedReview, self.hasJunk = nil, nil, false
    self:UpdateReview()
    self.window:SetHidden(true)
    self.returnWindow:SetHidden(true)
    self.buy.search:LoseFocus()
    self.sell.search:LoseFocus()
end

function V:Initialize(owner, label, button, backdrop)
    self.owner, self.Label, self.Button, self.Backdrop = owner, label, button, backdrop
    self.hidden, self.skipped = {}, {}
    owner.saved.vendorMarks = owner.saved.vendorMarks or {}
    local manager = SCENE_MANAGER:GetScene("store")
    if not manager or not STORE_WINDOW or not ZO_StoreManager_GetStoreItems then return end
    local w = WINDOW_MANAGER
    self.window = w:CreateTopLevelWindow("GridBagsVendorWindow")
    self.window:SetDimensions(994, 596)
    self.window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    self.window:SetDrawTier(DT_MEDIUM)
    self.window:SetMouseEnabled(true)
    self.window:SetHidden(true)
    backdrop(self.window)
    label(self.window, "GRIDBAGS | MERCHANT", 20, 12, "ZoFontWinH3")
    self.repairButton = button(self.window, "Repair", 742, 8, 108, function() self:Auxiliary(SI_STORE_MODE_REPAIR) end)
    button(self.window, "Buyback", 858, 8, 116, function() self:Auxiliary(SI_STORE_MODE_BUY_BACK) end)
    self.buy = self:Panel("Buy | Merchant stock", 20, true)
    self.sell = self:Panel("Sell | Backpack", 506, false)
    self.markedButton = button(self.window, "Review marked", 506, 483, 192, function() self:Next() end)
    button(self.window, "Sell junk...", 704, 483, 164, function() self:OpenJunkReview() end)
    button(self.window, "Log", 876, 483, 82, function() GridBags.ToolsUI:Show("history") end)
    self.message = label(self.window, "", 20, 526)
    label(self.window, "Buy: double-click or right-click for options | Sell: hover + sell key, double-click, or right-click to mark", 20, 560, "ZoFontGameSmall")
    self.reviewBox = w:CreateTopLevelWindow("GridBagsVendorReview")
    self.reviewBox:SetAnchor(CENTER, self.window, CENTER, 0, 0)
    self.reviewBox:SetDimensions(630, 155)
    self.reviewBox:SetDrawTier(DT_HIGH)
    self.reviewBox:SetMouseEnabled(true)
    backdrop(self.reviewBox)
    label(self.reviewBox, "Review marked stack", 16, 12, "ZoFontWinH3")
    self.reviewText = label(self.reviewBox, "", 16, 44)
    for i, action in ipairs({ { "Sell this stack", "sell" }, { "Skip this visit", "skip" },
        { "Remove mark", "remove" }, { "Stop reviewing", "stop" } }) do
        button(self.reviewBox, action[1], 14 + (i - 1) * 151, 105, 146, function() self:ResolveReview(action[2]) end)
    end
    self.junkBox = w:CreateTopLevelWindow("GridBagsVendorJunkReview")
    self.junkBox:SetAnchor(CENTER, self.window, CENTER, 0, 0)
    self.junkBox:SetDimensions(660, 412)
    self.junkBox:SetDrawTier(DT_HIGH)
    self.junkBox:SetMouseEnabled(true)
    backdrop(self.junkBox)
    label(self.junkBox, "Review ESO Junk sale", 16, 12, "ZoFontWinH3")
    self.junkSummary = label(self.junkBox, "", 16, 44)
    self.junkNotice = label(self.junkBox, "", 16, 69, "ZoFontGameSmall")
    self.junkRows = {}
    for i = 1, JUNK_PAGE_SIZE do
        local y = 97 + (i - 1) * 22
        local name = label(self.junkBox, "", 16, y)
        name:SetDimensions(454, 22)
        name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        self.junkRows[i] = { name = name, amount = label(self.junkBox, "", 490, y) }
    end
    local function page(direction)
        if self.junkReview then self.junkReview.page = self.junkReview.page + direction; self:UpdateReview() end
    end
    self.junkPrevious = button(self.junkBox, "Previous", 16, 326, 108, function() page(-1) end)
    self.junkNext = button(self.junkBox, "Next", 230, 326, 98, function() page(1) end)
    self.junkPage = label(self.junkBox, "", 137, 330)
    self.junkBox:SetHandler("OnMouseWheel", function(_, delta) if delta ~= 0 then page(delta > 0 and -1 or 1) end end)
    self.junkConfirm = button(self.junkBox, "Confirm junk sale", 16, 368, 188, function() self:ConfirmJunk() end)
    button(self.junkBox, "Cancel", 220, 368, 126, function() self:CancelJunkReview() end)
    self:UpdateReview()
    self.returnWindow = w:CreateTopLevelWindow("GridBagsVendorReturn")
    self.returnWindow:SetDimensions(210, 36)
    self.returnWindow:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -35, 55)
    self.returnWindow:SetMouseEnabled(true)
    self.returnWindow:SetHidden(true)
    button(self.returnWindow, "GridBags vendor grids", 0, 0, 210, function() self:Auxiliary(nil) end)
    self.sellKey = { alignment = KEYBIND_STRIP_ALIGN_RIGHT, {
        name = function() return self.hover and self:IsMarked(self.hover.item) and "Review sale" or "Sell" end,
        keybind = "UI_SHORTCUT_PRIMARY",
        callback = function() if self.hover and self.hover.item then self:Select(self.hover.item) end end,
    } }
    manager:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_SHOWN then
            self.open, self.stopped, self.skipped = true, false, {}
            if not self:AtMerchant() then return end
            self.window:SetScale(math.min(1, (GuiRoot:GetWidth() - 40) / self.window:GetWidth(), (GuiRoot:GetHeight() - 100) / self.window:GetHeight()))
            self.reviewBox:SetScale(self.window:GetScale())
            self.junkBox:SetScale(self.window:GetScale())
            self.buy.offset, self.sell.offset = 0, 0
            self.buy.search:SetText(""); self.sell.search:SetText("")
            self:Status("")
            self:Refresh()
            self.deferMarkedReview = true
            if self.hasJunk then
                if not self:OpenJunkReview() then self:ContinueMarkedAfterJunk() end
            else
                self:ContinueMarkedAfterJunk()
            end
        elseif (state == SCENE_HIDING or state == SCENE_HIDDEN) and self.open then
            self:Close()
        end
    end)
    local function update() if self.open and not self.window:IsHidden() then self:Refresh() end end
    GridBags.RegisterBagEvent("GridBagsVendor", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, update, BAG_BACKPACK)
    GridBags.RegisterBagEvent("GridBagsVendor", EVENT_INVENTORY_SLOT_LOCKED, update, BAG_BACKPACK)
    GridBags.RegisterBagEvent("GridBagsVendor", EVENT_INVENTORY_SLOT_UNLOCKED, update, BAG_BACKPACK)
    for _, event in ipairs({ EVENT_INVENTORY_FULL_UPDATE, EVENT_CURRENCY_UPDATE, EVENT_BUY_RECEIPT }) do
        EVENT_MANAGER:RegisterForEvent("GridBagsVendor", event, update)
    end
    if EVENT_SELL_RECEIPT then EVENT_MANAGER:RegisterForEvent("GridBagsVendor", EVENT_SELL_RECEIPT,
        function(_, name, qty, gold) self:Receipt(name, qty, gold) end) end
    if EVENT_UPDATE_BUYBACK then EVENT_MANAGER:RegisterForEvent("GridBagsVendor", EVENT_UPDATE_BUYBACK,
        function() self:Observe() end) end
    if EVENT_STORE_FAILURE then EVENT_MANAGER:RegisterForEvent("GridBagsVendor", EVENT_STORE_FAILURE,
        function(_, reason) if self.pending then self:Uncertain("ESO reported store failure " .. tostring(reason) .. ".") end end) end
    if EVENT_CLOSE_STORE then EVENT_MANAGER:RegisterForEvent("GridBagsVendor", EVENT_CLOSE_STORE,
        function() if self.open then self:Close() end end) end
    EVENT_MANAGER:RegisterForEvent("GridBagsVendor", EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function() self:Refresh() end)
end
