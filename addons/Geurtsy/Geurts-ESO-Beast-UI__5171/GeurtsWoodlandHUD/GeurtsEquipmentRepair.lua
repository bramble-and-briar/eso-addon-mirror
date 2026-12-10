local hud = GeurtsESOBeast.hud
local NAME = "GeurtsWoodlandEquipmentRepair"
local HOVER_ALPHA, PRESS_ALPHA = 0.17, 0.32
local repair = {}
local trace = GeurtsESOBeast.log.For("HUD", "EquipmentRepair")

local function CanReadInventory()
    return IsPlayerActivated() and not SCENE_MANAGER.isLoadingScreenShown
end

local function IsKitBag(bag)
    return bag == BAG_BACKPACK or (bag == BAG_VENGEANCE and IsCurrentCampaignVengeanceRuleset())
end

local function CanUseKit(bag, slot)
    local usable, actionSlotOnly = IsItemUsable(bag, slot)
    return usable and not actionSlotOnly and CanInteractWithItem(bag, slot)
end

local function CurrentKitCount(kit, allowEmpty)
    local bag, slot = kit.bag, kit.slot
    if not IsKitBag(bag) then return end
    local link = GetItemLink(bag, slot)
    if not link or link == "" then return allowEmpty and 0 or nil end
    if link ~= kit.link or GetItemType(bag, slot) ~= kit.itemType then return end
    local id = GetItemUniqueId(bag, slot)
    if kit.id and id then
        if not AreId64sEqual(kit.id, id) then return end
    elseif kit.id ~= id then
        return
    end
    return GetSlotStackSize(bag, slot)
end

local function ReadKits()
    local single, display, byName = {}, {}, {}
    local function ReadBag(bag)
        for slot in ZO_IterateBagSlots(bag) do
            local itemType = GetItemType(bag, slot)
            local kind, instant
            if itemType == ITEMTYPE_CROWN_REPAIR then
                kind, instant = "Repair all", true
            elseif itemType == ITEMTYPE_GROUP_REPAIR then
                kind, instant = "Group repair", true
            elseif itemType ~= ITEMTYPE_AVA_REPAIR and IsItemNonCrownRepairKit(bag, slot) then
                kind = "Single item"
            end
            if kind then
                local icon, count = GetItemInfo(bag, slot)
                if count > 0 then
                    local name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemName(bag, slot))
                    local key = kind .. name
                    local entry = byName[key]
                    if not entry then
                        entry = { key = key, name = name, kind = kind, icon = icon, count = 0, instant = instant }
                        byName[key] = entry
                        display[#display + 1] = entry
                    end
                    entry.count = entry.count + count
                    if instant then
                        if not entry.stack and CanUseKit(bag, slot) then
                            entry.stack = { bag = bag, slot = slot, link = GetItemLink(bag, slot), itemType = itemType,
                                id = GetItemUniqueId(bag, slot) }
                        end
                    elseif CanInteractWithItem(bag, slot) then
                        single[#single + 1] = {
                            bag = bag, slot = slot, count = count, link = GetItemLink(bag, slot),
                            tier = GetRepairKitTier(bag, slot), itemType = itemType, id = GetItemUniqueId(bag, slot),
                        }
                    end
                end
            end
        end
    end
    ReadBag(BAG_BACKPACK)
    if IsCurrentCampaignVengeanceRuleset() then ReadBag(BAG_VENGEANCE) end
    table.sort(display, function(a, b) return a.name < b.name end)
    return single, display
end

local function BestSingleKit(item, kits)
    local best, bestAmount
    local missing = 100 - item.condition
    if missing <= 0 then return end
    for _, kit in ipairs(kits) do
        local amount = math.min(missing, GetAmountRepairKitWouldRepairItem(BAG_WORN, item.slot, kit.bag, kit.slot))
        if amount > 0 and (not best or amount > bestAmount or amount == bestAmount and kit.tier < best.tier) then
            best, bestAmount = kit, amount
        end
    end
    return best
end

local function CurrentCondition(item)
    local slot = item.slot
    if not DoesItemHaveDurability(BAG_WORN, slot) then return end
    local id = GetItemUniqueId(BAG_WORN, slot)
    if item.id and id then
        if not AreId64sEqual(item.id, id) then return end
    elseif GetItemLink(BAG_WORN, slot) ~= item.link then
        return
    end
    return GetItemCondition(BAG_WORN, slot)
end

function repair:ReadEquipment()
    local items = {}
    self.readCondition(function(slot, condition)
        local icon = GetItemInfo(BAG_WORN, slot)
        items[#items + 1] = {
            slot = slot, condition = condition, icon = icon, id = GetItemUniqueId(BAG_WORN, slot),
            link = GetItemLink(BAG_WORN, slot), location = GetString("SI_EQUIPSLOT", slot),
            name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemName(BAG_WORN, slot)),
        }
    end)
    return items
end

function repair:Refresh()
    if not self.open then return end
    if not CanReadInventory() then self:Suspend() return end
    local items = self:ReadEquipment()
    local single, kits = ReadKits()
    local damaged = false
    for index, item in ipairs(items) do
        local row = self.gearRows[index] or self:CreateGearRow(index)
        row.item = item
        local enabled = not self.pending and BestSingleKit(item, single) ~= nil
        damaged = damaged or item.condition < 100
        row.control:SetHidden(false)
        row.control:SetEnabled(enabled)
        row.control:SetAlpha(enabled and 1 or 0.46)
        row.icon:SetTexture(item.icon)
        row.name:SetText(item.name)
        row.location:SetText(item.location)
        row.condition:SetText(zo_strformat(SI_ITEM_CONDITION_PERCENT, item.condition))
    end
    for index = #items + 1, #self.gearRows do self.gearRows[index].control:SetHidden(true) end
    local canUseInstantKit = damaged and not self.pending and not IsUnitInCombat("player")
    for index, kit in ipairs(kits) do
        local row = self.kitRows[index] or self:CreateKitRow(index)
        row.kit = kit
        row.control:SetHidden(false)
        row.button:SetHidden(not kit.instant)
        row.enabled = not not (canUseInstantKit and kit.stack)
        row.button:SetEnabled(row.enabled)
        if not row.enabled then row.resetAnimation() end
        local dimmed = not damaged or kit.instant and not row.enabled
        row.control:SetAlpha(dimmed and 0.46 or 1)
        row.icon:SetDesaturation(dimmed and 1 or 0)
        row.icon:SetTexture(kit.icon)
        row.name:SetText(kit.name)
        row.kind:SetText(kit.kind)
        row.count:SetText(string.format("×%d", kit.count))
    end
    for index = #kits + 1, #self.kitRows do self.kitRows[index].control:SetHidden(true) end
    self.gearEmpty:SetHidden(#items > 0)
    self.kitsEmpty:SetHidden(#kits > 0)
end

function repair:Finish(message, outcome)
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    if self.pending then trace.Event("repair-finished", "outcome", outcome) end
    self.pending = nil
    if self.open then
        self.status:SetText(message)
        self:Refresh()
    end
end

function repair:CheckRequest()
    local pending = self.pending
    if not pending then return end
    if not CanReadInventory() then
        self:Suspend()
        return
    end
    local matchedItem, improvedCondition = false, false
    for _, item in ipairs(pending.items) do
        local condition = CurrentCondition(item)
        if condition then
            matchedItem = true
            if condition > item.condition then
                improvedCondition = true
                break
            end
        end
    end
    if not matchedItem then
        self:Finish("Equipped gear changed.", "gear-changed")
        return
    end
    local kit = pending.kit
    local count = CurrentKitCount(kit, true)
    if not count then
        self:Finish("Repair kit stack changed before ESO confirmed the repair.", "kit-stack-changed")
        return
    end
    if improvedCondition and count < kit.count then
        self:Finish(pending.kitName and pending.kitName .. " used." or "Item repaired.", "confirmed")
    elseif GetFrameTimeSeconds() >= pending.expires then
        self:Finish("ESO did not confirm the repair.", "confirmation-timeout")
    end
end

function repair:Request(items, kit, kitName)
    if not CanReadInventory() then
        self:Suspend()
        return
    end
    local count = CurrentKitCount(kit)
    if not count or count == 0 then
        trace.Event("repair-aborted", "reason", "kit-stack-changed")
        self.status:SetText("This repair kit is no longer available.")
        self:Refresh()
        return
    end
    kit.count = count
    self.pending = {
        items = items, kit = kit, kitName = kitName,
        expires = GetFrameTimeSeconds() + 5,
    }
    trace.Event("repair-requested", "instant-kit", kitName ~= nil, "items", #items)
    if kitName then
        if not CallSecureProtected("UseItem", kit.bag, kit.slot) then
            self:Finish("ESO couldn't use this repair kit.", "use-rejected")
            return
        end
    else
        RepairItemWithRepairKit(BAG_WORN, items[1].slot, kit.bag, kit.slot)
    end
    if not self.pending then return end
    self.status:SetText("Repairing…")
    self:Refresh()
    if self.pending then EVENT_MANAGER:RegisterForUpdate(NAME, 100, function() self:CheckRequest() end) end
end

function repair:RepairOne(item)
    if not self.open or self.pending then return end
    if not CanReadInventory() then self:Suspend() return end
    local condition = CurrentCondition(item)
    if not condition then
        self.status:SetText("Equipped gear changed. Select an item again.")
        self:Refresh()
        return
    end
    item.condition = condition
    local single = ReadKits()
    local kit = BestSingleKit(item, single)
    if not kit then
        self.status:SetText("No single-item kit can repair this piece.")
        self:Refresh()
        return
    end
    self:Request({item}, kit)
end

function repair:UseKit(entry)
    if not self.open or self.pending or not entry.stack then return end
    if not CanReadInventory() then self:Suspend() return end
    if IsUnitInCombat("player") then
        self.status:SetText("Use this kit after combat.")
        self:Refresh()
        return
    end
    local kit = entry.stack
    local bag, slot = kit.bag, kit.slot
    local count = CurrentKitCount(kit)
    if not count or count == 0 or not CanUseKit(bag, slot) then
        trace.Event("repair-aborted", "reason", "kit-unavailable")
        self.status:SetText("This repair kit is no longer available.")
        self:Refresh()
        return
    end
    local damaged = {}
    for _, item in ipairs(self:ReadEquipment()) do
        if item.condition < 100 then damaged[#damaged + 1] = item end
    end
    if #damaged > 0 then
        self:Request(damaged, kit, entry.name)
    else
        self:Refresh()
    end
end

function repair:Close()
    if not self.open then return end
    self.open = nil
    self.control:SetHidden(true)
end

function repair:Suspend()
    self:Close()
    if self.pending then self:Finish(nil, "world-transition") end
end

function repair:Toggle()
    if self.open then self:Close() return end
    if not CanReadInventory() then return end
    self.open = true
    self.status:SetText(self.pending and "Repairing…" or "")
    for _, row in ipairs(self.gearRows) do row.pressed = nil end
    for _, row in ipairs(self.kitRows) do row.pressed = nil end
    ZO_Scroll_ResetToTop(self.gearScroll)
    ZO_Scroll_ResetToTop(self.kitScroll)
    self:Refresh()
    self.control:SetHidden(not self.open)
end

function repair:CreateGearRow(index)
    local ui, width, height = self.ui, 344, 35
    local row = {}
    row.control = ui.Button(self.gearBody, width, height, 0, (index - 1) * 38, function()
        local item = row.pressed
        row.pressed = nil
        if item then self:RepairOne(item) end
    end, { rounded = true })
    row.control:SetHandler("OnMouseDown", function(_, mouseButton)
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT then row.pressed = row.item end
    end)
    row.icon = ui.Control(row.control, CT_TEXTURE, 27, 27, 5, 4)
    row.icon:SetDrawLayer(DL_CONTROLS)
    row.name = ui.Label(row.control, width - 100, 18, 39, 2, 16, ui.colors.text)
    row.location = ui.Label(row.control, width - 100, 14, 39, 19, 12, ui.colors.muted)
    row.condition = ui.Label(row.control, 47, height, width - 55, 0, 16, ui.colors.text, TEXT_ALIGN_RIGHT)
    self.gearRows[index] = row
    return row
end

function repair:CreateKitRow(index)
    local ui, width = self.ui, 300
    local control = ui.Control(self.kitBody, CT_CONTROL, width, 35, 0, (index - 1) * 38)
    local row = { control = control }
    row.button = ui.Button(control, width, 35, 0, 0, function()
        local kit = row.pressed
        row.pressed = nil
        if row.enabled and kit and row.kit.key == kit.key then self:UseKit(kit) end
    end, { rounded = true, customHover = true })

    local function Highlight(color, maxAlpha)
        local highlight = ui.Backdrop(row.button, width - 4, 31, 2, 2, color, color)
        highlight:SetDrawLayer(DL_CONTROLS)
        highlight:SetMouseEnabled(false)
        highlight:SetAlpha(0)
        local animation = ZO_AlphaAnimation:New(highlight)
        animation:SetMinMaxAlpha(0, maxAlpha)
        return animation
    end
    local hover = Highlight(ui.colors.gold, HOVER_ALPHA)
    local press = Highlight(ui.colors.gold, PRESS_ALPHA)
    local function FadeOut(animation, duration, maxAlpha)
        if animation:GetControl():GetAlpha() > 0 then
            -- ESO multiplies the fade-out duration by its starting alpha.
            animation:FadeOut(0, duration / maxAlpha)
        else
            animation:Stop()
        end
    end
    function row.resetAnimation()
        hover:Stop()
        hover:GetControl():SetAlpha(0)
        press:Stop()
        press:GetControl():SetAlpha(0)
    end
    row.button:SetHandler("OnMouseEnter", function()
        if row.enabled then hover:FadeIn(0, 90) end
    end)
    row.button:SetHandler("OnMouseExit", function()
        FadeOut(hover, 120, HOVER_ALPHA)
        FadeOut(press, 90, PRESS_ALPHA)
    end)
    row.button:SetHandler("OnMouseDown", function(_, mouseButton)
        if row.enabled and mouseButton == MOUSE_BUTTON_INDEX_LEFT then
            row.pressed = row.kit
            press:FadeIn(0, 45)
        end
    end)
    row.button:SetHandler("OnMouseUp", function(_, mouseButton)
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT then FadeOut(press, 100, PRESS_ALPHA) end
    end)
    row.button:SetHandler("OnEffectivelyHidden", row.resetAnimation)
    row.icon = ui.Control(control, CT_TEXTURE, 25, 25, 5, 5)
    row.icon:SetDrawLayer(DL_OVERLAY)
    row.icon:SetMouseEnabled(false)
    row.name = ui.Label(control, width - 83, 18, 35, 2, 16, ui.colors.text)
    row.kind = ui.Label(control, width - 83, 14, 35, 19, 12, ui.colors.muted)
    row.count = ui.Label(control, 40, 35, width - 47, 0, 15, ui.colors.text, TEXT_ALIGN_RIGHT)
    for _, label in ipairs({ row.name, row.kind, row.count }) do
        label:SetDrawLayer(DL_TEXT)
        label:SetMouseEnabled(false)
    end
    self.kitRows[index] = row
    return row
end

function repair:Initialize(parent, ui, readCondition)
    local width, height = 716, 420
    local panel = ui.Control(parent, CT_CONTROL, width, height, 0, 0)
    panel:ClearAnchors()
    panel:SetAnchor(CENTER, GuiRoot, CENTER)
    panel:SetDrawTier(DT_HIGH)
    panel:SetMouseEnabled(true)
    panel:SetHidden(true)
    self.control, self.ui, self.readCondition = panel, ui, readCondition
    self.gearRows, self.kitRows = {}, {}
    local colors = ui.colors
    local background = ui.Backdrop(panel, width, height, 0, 0, colors.panel, colors.border)
    ui.RoundPanel(background)
    ui.Label(panel, 260, 32, 14, 8, 23, colors.green, nil, true):SetText("Repair")
    local function Button(text, buttonWidth, x, callback)
        local button, label = ui.Button(panel, buttonWidth, 30, x, 9, callback, { rounded = true })
        ui.SetLabelSize(label, 14)
        label:SetText(text)
        return button
    end
    Button("Close", 70, width - 84, function() self:Close() end)
    local function CreateList(name, x, listWidth, title, emptyText)
        ui.Label(panel, listWidth, 24, x, 43, 15, colors.green, nil, true):SetText(title)
        local scroll = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. name, panel, "ZO_ScrollContainer")
        scroll:SetDimensions(listWidth, 311)
        scroll:SetAnchor(TOPLEFT, panel, TOPLEFT, x, 70)
        ZO_Scroll_SetUseFadeGradient(scroll, false)
        local body = scroll:GetNamedChild("ScrollChild")
        body:SetResizeToFitPadding(0, 4)
        local empty = ui.Label(panel, listWidth, 35, x, 70, 16, colors.muted)
        empty:SetText(emptyText)
        return scroll, body, empty
    end
    self.gearScroll, self.gearBody, self.gearEmpty = CreateList("Gear", 14, 366, "Equipped gear", "No gear with durability equipped")
    self.kitScroll, self.kitBody, self.kitsEmpty = CreateList("Kits", 382, 320, "Repair kits", "No repair kits in your inventory")
    self.status = ui.Label(panel, width - 28, 27, 14, 384, 15, colors.text)
    local function FitToScreen()
        panel:SetScale(math.min(1, GuiRoot:GetWidth() / (width + 20), GuiRoot:GetHeight() / (height + 20)))
    end
    FitToScreen()
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SCREEN_RESIZED, FitToScreen)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function() self:Refresh() end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_FULL_UPDATE, function() self:Refresh() end)
    local function RefreshOpenPanel()
        if self.open then self:Refresh() end
    end
    hud.RegisterInventoryEvent(NAME, BAG_WORN, RefreshOpenPanel)
    hud.RegisterInventoryEvent(NAME, BAG_BACKPACK, RefreshOpenPanel)
    hud.RegisterInventoryEvent(NAME, BAG_VENGEANCE, function()
        if IsCurrentCampaignVengeanceRuleset() then RefreshOpenPanel() end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ITEM_REPAIR_FAILURE, function(_, reason)
        if self.pending then
            trace.Event("repair-failure", "reason", reason)
            self:Finish(GetString("SI_ITEMREPAIRREASON", reason), "failed")
        end
    end)
end

hud.equipmentRepair = repair
