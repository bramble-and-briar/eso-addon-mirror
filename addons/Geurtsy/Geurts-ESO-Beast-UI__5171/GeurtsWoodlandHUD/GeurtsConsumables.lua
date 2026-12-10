local hud = GeurtsESOBeast.hud
local NAME = "GeurtsWoodlandConsumables"
local ROWS_PER_PAGE = 7
local LIST_TOP, ROW_STEP, INSET = 48, 38, 14
local STATUS_SPACE, PAGE_SPACE = 26, 40
local picker = {}
local trace = GeurtsESOBeast.log.For("HUD", "Consumables")
local categories = {
    food = { itemType = ITEMTYPE_FOOD, title = "Eat", empty = "No food in your inventory" },
    drink = { itemType = ITEMTYPE_DRINK, title = "Drink", empty = "No drinks in your inventory" },
}

local function IsInventoryBag(bag)
    return bag == BAG_BACKPACK or (bag == BAG_VENGEANCE and IsCurrentCampaignVengeanceRuleset())
end

local function CanReadInventory()
    return IsPlayerActivated() and not SCENE_MANAGER.isLoadingScreenShown
end

local function SortItems(a, b)
    if a.name ~= b.name then return a.name < b.name end
    if a.bag ~= b.bag then return a.bag < b.bag end
    return a.slot < b.slot
end

local function SameItemId(a, b)
    if a and b then return AreId64sEqual(a, b) end
    return a == b
end

local function SameStack(a, b)
    return a and b and a.bag == b.bag and a.slot == b.slot and a.link == b.link
        and SameItemId(a.id, b.id)
end

local function IsCurrentStack(item)
    return IsInventoryBag(item.bag) and GetItemLink(item.bag, item.slot) == item.link
        and SameItemId(item.id, GetItemUniqueId(item.bag, item.slot))
end

function picker:HideTooltip()
    if not self.tooltipOwner then return end
    if ItemTooltip:GetOwner() == self.tooltipOwner then ClearTooltip(ItemTooltip) end
    self.tooltipOwner = nil
end

function picker:Close()
    if not self.category then return end
    self.category = nil
    self:HideTooltip()
    self.control:SetHidden(true)
end

function picker:ShowPage(page)
    local pages = math.max(1, math.ceil(#self.items / ROWS_PER_PAGE))
    local visibleRows = math.max(1, math.min(#self.items, ROWS_PER_PAGE))
    local statusTop = LIST_TOP + visibleRows * ROW_STEP
    self.control:SetHeight(statusTop + STATUS_SPACE + (pages > 1 and PAGE_SPACE or 0))
    self.status:ClearAnchors()
    self.status:SetAnchor(TOPLEFT, self.control, TOPLEFT, INSET, statusTop)
    self.page = math.max(1, math.min(page, pages))
    local first = (self.page - 1) * ROWS_PER_PAGE
    for index, row in ipairs(self.rows) do
        local item = self.items[first + index]
        if self.tooltipOwner == row.button and not SameStack(row.item, item) then
            self:HideTooltip()
        end
        row.item = item
        row.button:SetHidden(not item)
        if item then
            row.icon:SetTexture(item.icon)
            row.name:SetText(item.name)
            row.count:SetText(string.format("×%d", item.count))
        end
    end
    self.empty:SetHidden(#self.items > 0)
    self.previous:SetHidden(pages == 1)
    self.previous:SetEnabled(self.page > 1)
    self.next:SetHidden(pages == 1)
    self.next:SetEnabled(self.page < pages)
    self.pages:SetHidden(pages == 1)
    self.pages:SetText(string.format("%d / %d", self.page, pages))
end

function picker:Refresh()
    if not self.category then return end
    if not CanReadInventory() then self:Close() return end
    local items = {}
    local function ReadBag(bag)
        for slot in ZO_IterateBagSlots(bag) do
            if GetItemType(bag, slot) == self.category.itemType then
                local icon, count = GetItemInfo(bag, slot)
                if count > 0 then
                    items[#items + 1] = {
                        bag = bag, slot = slot, count = count, icon = icon, link = GetItemLink(bag, slot),
                        id = GetItemUniqueId(bag, slot),
                        name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemName(bag, slot)),
                    }
                end
            end
        end
    end
    ReadBag(BAG_BACKPACK)
    if IsCurrentCampaignVengeanceRuleset() then ReadBag(BAG_VENGEANCE) end
    table.sort(items, SortItems)
    self.items = items
    self:ShowPage(self.page)
end

function picker:Open(kind)
    if not CanReadInventory() then return end
    local category = categories[kind]
    if self.category == category then
        self:Close()
        return
    end
    self.category, self.page = category, 1
    for _, row in ipairs(self.rows) do row.pressedItem = nil end
    self.title:SetText(category.title)
    self.empty:SetText(category.empty)
    self.status:SetText("")
    self:Refresh()
    self.control:SetHidden(not self.category)
end

function picker:UseItem(item)
    if not self.category or not CanReadInventory() then
        trace.Event("use-aborted", "reason", "world-transition")
        self:Close()
        return
    end
    local bag, slot = item.bag, item.slot
    if not IsCurrentStack(item) or GetItemType(bag, slot) ~= self.category.itemType then
        trace.Event("use-aborted", "reason", "stack-changed")
        self:Refresh()
        self.status:SetText("Inventory changed. Choose an item again.")
        return
    end
    if IsUnitInCombat("player") then
        self.status:SetText("Use this item after combat.")
        return
    end
    local usable, actionSlotOnly = IsItemUsable(bag, slot)
    if not usable or actionSlotOnly or not CanInteractWithItem(bag, slot) then
        self.status:SetText("You can't use this item right now.")
        return
    end
    if GetItemCooldownInfo(bag, slot) > 0 then
        self.status:SetText("This item is on cooldown.")
        return
    end
    local category = self.category.title
    local accepted = CallSecureProtected("UseItem", bag, slot)
    trace.Event("use-requested", "category", category, "accepted", accepted == true)
    if not accepted then
        self.status:SetText("ESO couldn't use this item right now.")
        return
    end
    self:Close()
end

function picker:Initialize(parent, ui)
    local width, rowHeight = 450, 34
    local rowWidth = width - 2 * INSET
    local statusTop = LIST_TOP + ROWS_PER_PAGE * ROW_STEP
    local footerTop = statusTop + STATUS_SPACE
    local height = footerTop + PAGE_SPACE
    local colors = ui.colors
    local panel = ui.Control(parent, CT_CONTROL, width, height, 0, 0)
    panel:ClearAnchors()
    panel:SetAnchor(CENTER, GuiRoot, CENTER)
    panel:SetDrawTier(DT_HIGH)
    panel:SetMouseEnabled(true)
    panel:SetHidden(true)
    self.control = panel

    local background = ui.Backdrop(panel, width, height, 0, 0, colors.panel, colors.border)
    background:ClearAnchors()
    background:SetAnchorFill(panel)
    ui.RoundPanel(background)
    self.title = ui.Label(panel, 260, 32, INSET, 8, 23, colors.green, nil, true)
    self.status = ui.Label(panel, rowWidth, 24, INSET, statusTop, 15, colors.gold, TEXT_ALIGN_CENTER)
    self.empty = ui.Label(panel, rowWidth, rowHeight, INSET, LIST_TOP, 17, colors.text, TEXT_ALIGN_CENTER)

    local function Button(text, buttonWidth, x, y, callback)
        local button, label = ui.Button(panel, buttonWidth, 30, x, y, callback, { rounded = true })
        ui.SetLabelSize(label, 14)
        label:SetText(text)
        return button
    end
    Button("Close", 70, width - INSET - 70, 9, function() self:Close() end)
    self.previous = Button("Previous", 92, INSET, footerTop, function() self:ShowPage(self.page - 1) end)
    self.next = Button("Next", 92, width - INSET - 92, footerTop, function() self:ShowPage(self.page + 1) end)
    self.pages = ui.Label(panel, 120, 30, (width - 120) / 2, footerTop, 15, colors.text, TEXT_ALIGN_CENTER)

    local function Scroll(_, delta) self:ShowPage(self.page - delta) end
    panel:SetHandler("OnMouseWheel", Scroll)
    self.rows = {}
    for index = 1, ROWS_PER_PAGE do
        local row = {}
        row.button = ui.Button(panel, rowWidth, rowHeight, INSET, LIST_TOP + (index - 1) * ROW_STEP, function()
            local item = row.pressedItem
            row.pressedItem = nil
            if not self.category or not item then return end
            if SameStack(row.item, item) then
                self:UseItem(item)
            else
                trace.Event("use-aborted", "reason", "row-changed")
                self.status:SetText("Inventory changed. Choose an item again.")
            end
        end, { rounded = true })
        row.button:SetHandler("OnMouseDown", function(_, mouseButton)
            if mouseButton == MOUSE_BUTTON_INDEX_LEFT then row.pressedItem = row.item end
        end)
        row.button:SetHandler("OnMouseWheel", Scroll)
        row.button:SetHandler("OnMouseEnter", function(control)
            local item = row.item
            if not self.category or not item or not CanReadInventory() or not IsCurrentStack(item) then return end
            self:HideTooltip()
            self.tooltipOwner = control
            InitializeTooltip(ItemTooltip, control, LEFT, 6, 0, RIGHT)
            ItemTooltip:SetBagItem(item.bag, item.slot)
        end)
        row.button:SetHandler("OnMouseExit", function(control)
            if self.tooltipOwner == control then self:HideTooltip() end
        end)
        row.icon = ui.Control(row.button, CT_TEXTURE, 26, 26, 5, 4)
        row.icon:SetDrawLayer(DL_CONTROLS)
        row.name = ui.Label(row.button, rowWidth - 100, rowHeight, 40, 0, 17, colors.text)
        row.count = ui.Label(row.button, 48, rowHeight, rowWidth - 58, 0, 15, colors.text, TEXT_ALIGN_RIGHT)
        self.rows[index] = row
    end
    local function FitToScreen()
        panel:SetScale(math.min(1, GuiRoot:GetWidth() / (width + 20), GuiRoot:GetHeight() / (height + 20)))
    end
    FitToScreen()
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SCREEN_RESIZED, FitToScreen)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_FULL_UPDATE, function() self:Refresh() end)
    hud.RegisterInventoryEvent(NAME, BAG_BACKPACK, function() self:Refresh() end)
    hud.RegisterInventoryEvent(NAME, BAG_VENGEANCE, function()
        if IsCurrentCampaignVengeanceRuleset() then self:Refresh() end
    end)
end

hud.consumables = picker
