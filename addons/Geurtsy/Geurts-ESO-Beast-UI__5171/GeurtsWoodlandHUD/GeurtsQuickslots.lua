local hud = GeurtsESOBeast.hud
local trace = GeurtsESOBeast.log.For("HUD", "Quickslots")
local CATEGORY = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
local EMPTY_ICON = "EsoUI/Art/Quickslots/quickslot_emptySlot.dds"
local ROWS_PER_PAGE = 11
local PICKER_NAME = "GeurtsWoodlandQuickslotPicker"
local picker = {}
local drag = {}
local modifierLabels = { [KEY_CTRL] = "C", [KEY_ALT] = "A", [KEY_SHIFT] = "S", [KEY_COMMAND] = "Cmd" }
local filters = {
    { id = "all", label = "All", width = 36 },
    { id = "items", label = "Items", width = 52, actionType = ACTION_TYPE_ITEM },
    { id = "food", label = "Food", width = 48, itemType = ITEMTYPE_FOOD },
    { id = "potions", label = "Potions", width = 69, itemType = ITEMTYPE_POTION },
    { id = "collectibles", label = "Collectibles", width = 105, actionType = ACTION_TYPE_COLLECTIBLE },
    { id = "quest", label = "Quest Items", width = 96, actionType = ACTION_TYPE_QUEST_ITEM },
    { id = "emotes", label = "Emotes", width = 60, actionType = ACTION_TYPE_EMOTE },
    { id = "chat", label = "Quick Chat", width = 91, actionType = ACTION_TYPE_QUICK_CHAT },
}

local filtersById = {}
for _, filter in ipairs(filters) do filtersById[filter.id] = filter end

function picker.FilterChoices()
    local choices, values = {"Last used category"}, {"last"}
    for _, filter in ipairs(filters) do
        choices[#choices + 1], values[#values + 1] = filter.label, filter.id
    end
    return choices, values
end

local validators = {
    [ACTION_TYPE_COLLECTIBLE] = IsValidCollectibleForSlot,
    [ACTION_TYPE_QUEST_ITEM] = IsValidQuestItemForSlot,
    [ACTION_TYPE_EMOTE] = IsValidEmoteForSlot,
    [ACTION_TYPE_QUICK_CHAT] = IsValidQuickChatForSlot,
}

local function AddNonInventoryOptions(CanAddAction, AddAction)
    local collectibles = ZO_COLLECTIBLE_DATA_MANAGER:GetAllCollectibleDataObjects(
        { ZO_CollectibleCategoryData.IsStandardCategory },
        { ZO_CollectibleData.IsUnlocked, ZO_CollectibleData.IsValidForPlayer, ZO_CollectibleData.IsSlottable })
    for _, data in ipairs(collectibles) do
        local id = data:GetId()
        if CanAddAction(ACTION_TYPE_COLLECTIBLE, id) then
            AddAction(ACTION_TYPE_COLLECTIBLE, id, "Collectible", data:GetNameWithNickname(), data:GetIcon())
        end
    end
    for index = 1, GetNumEmotes() do
        local slashName, category, id, name = GetEmoteInfo(index)
        local collectibleId = slashName ~= "" and GetEmoteCollectibleId(index)
        if slashName ~= "" and (not collectibleId or IsCollectibleUnlocked(collectibleId))
            and CanAddAction(ACTION_TYPE_EMOTE, id) then
            AddAction(ACTION_TYPE_EMOTE, id, "Emote", zo_strformat(SI_PLAYER_EMOTE_NAME, name),
                PLAYER_EMOTE_MANAGER:GetSharedEmoteIconForCategory(category))
        end
    end
    local quickChatIcon
    for _, id in ipairs(QUICK_CHAT_MANAGER:BuildQuickChatList()) do
        if CanAddAction(ACTION_TYPE_QUICK_CHAT, id) then
            quickChatIcon = quickChatIcon or GetQuickChatCategoryKeyboardIcons()
            AddAction(ACTION_TYPE_QUICK_CHAT, id, "Quick chat", QUICK_CHAT_MANAGER:GetFormattedQuickChatName(id), quickChatIcon)
        end
    end
end

local function ReadOptions(slot, sortOrder, previous)
    local options = {}
    local function Add(kind, name, icon, data)
        if not name or name == "" then return end
        data.kind, data.name, data.icon = kind, name, icon or EMPTY_ICON
        data.search = zo_strlower(name .. " " .. kind)
        data.order = #options + 1
        options[data.order] = data
    end
    local function CanAddAction(actionType, id)
        return id and validators[actionType](id, slot, CATEGORY)
    end
    local function AddAction(actionType, id, kind, name, icon)
        Add(kind, name, icon, { actionType = actionType, id = id })
    end
    local function AddBag(bag)
        for index in ZO_IterateBagSlots(bag) do
            if IsValidItemForSlot(bag, index, slot, CATEGORY) then
                local icon, count = GetItemInfo(bag, index)
                if count > 0 then
                    Add("Item", zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemName(bag, index)), icon, {
                        bag = bag, index = index, link = GetItemLink(bag, index), count = count,
                        actionType = ACTION_TYPE_ITEM, itemType = GetItemType(bag, index),
                    })
                end
            end
        end
    end

    AddBag(BAG_BACKPACK)
    if IsCurrentCampaignVengeanceRuleset() then AddBag(BAG_VENGEANCE) end

    for _, questItems in pairs(SHARED_INVENTORY:GenerateFullQuestCache()) do
        for _, data in pairs(questItems) do
            local id = data.questItemId
            if id and CanQuickslotQuestItemById(id) and CanAddAction(ACTION_TYPE_QUEST_ITEM, id) then
                AddAction(ACTION_TYPE_QUEST_ITEM, id, "Quest item", data.name, data.iconFile)
            end
        end
    end
    if previous then
        for _, option in ipairs(previous) do
            if not option.bag and option.actionType ~= ACTION_TYPE_QUEST_ITEM then
                option.order = #options + 1
                options[option.order] = option
            end
        end
    else
        AddNonInventoryOptions(CanAddAction, AddAction)
    end

    table.sort(options, function(left, right)
        if sortOrder == "stack" then
            local leftCount, rightCount = left.count or 0, right.count or 0
            if leftCount ~= rightCount then return leftCount > rightCount end
        end
        if left.search == right.search then return left.order < right.order end
        if sortOrder == "descending" then return left.search > right.search end
        return left.search < right.search
    end)
    return options
end

local function AssignItemInBag(link, slot, bag)
    for index in ZO_IterateBagSlots(bag) do
        if IsValidItemForSlot(bag, index, slot, CATEGORY) and GetItemLink(bag, index) == link then
            return CallSecureProtected("SelectSlotItem", bag, index, slot, CATEGORY)
        end
    end
end

local function AssignItemByLink(link, slot)
    if not link or link == "" then return false end
    return AssignItemInBag(link, slot, BAG_BACKPACK)
        or (IsCurrentCampaignVengeanceRuleset() and AssignItemInBag(link, slot, BAG_VENGEANCE))
end

local function AssignOption(option, slot)
    if option.bag then
        local bag, index, link = option.bag, option.index, option.link
        if not link or link == "" then return false end
        local eligible = bag == BAG_BACKPACK or (bag == BAG_VENGEANCE and IsCurrentCampaignVengeanceRuleset())
        if eligible and GetItemLink(bag, index) == link and IsValidItemForSlot(bag, index, slot, CATEGORY) then
            return CallSecureProtected("SelectSlotItem", bag, index, slot, CATEGORY)
        end
        return AssignItemByLink(link, slot)
    end
    if not validators[option.actionType](option.id, slot, CATEGORY) then return false end
    return CallSecureProtected("SelectSlotSimpleAction", option.actionType, option.id, slot, CATEGORY)
end

local function ReadAssignment(slot)
    local actionType = GetSlotType(slot, CATEGORY)
    if actionType == ACTION_TYPE_NOTHING then return end
    return {
        actionType = actionType,
        id = GetSlotBoundId(slot, CATEGORY),
        link = actionType == ACTION_TYPE_ITEM and GetSlotItemLink(slot, CATEGORY) or nil,
    }
end

local function AssignmentMatches(slot, assignment)
    return GetSlotType(slot, CATEGORY) == assignment.actionType
        and GetSlotBoundId(slot, CATEGORY) == assignment.id
        and (not assignment.link or GetSlotItemLink(slot, CATEGORY) == assignment.link)
end

local function RestoreAssignment(assignment, slot)
    if assignment.link then return AssignItemByLink(assignment.link, slot) end
    if validators[assignment.actionType] then return AssignOption(assignment, slot) end
end

local function MoveAssignment(source, target, assignment)
    trace.Event("move-request", source, target)
    if source == target or GetCursorContentType() ~= MOUSE_CONTENT_EMPTY
        or IsActionSlotRestricted(source, CATEGORY) or IsActionSlotRestricted(target, CATEGORY)
        or not AssignmentMatches(source, assignment) then return end

    if AssignmentMatches(target, assignment) then return end
    local displaced = ReadAssignment(target)
    if not CallSecureProtected("PickupAction", source, CATEGORY)
        or GetCursorContentType() == MOUSE_CONTENT_EMPTY then return end
    CallSecureProtected("PlaceInActionBar", target, CATEGORY)

    -- ESO can leave either the displaced assignment or a rejected drop on the cursor.
    if GetCursorContentType() ~= MOUSE_CONTENT_EMPTY then
        CallSecureProtected("PlaceInActionBar", source, CATEGORY)
        if GetCursorContentType() ~= MOUSE_CONTENT_EMPTY then return end
    end
    if not AssignmentMatches(target, assignment) then
        if not AssignmentMatches(source, assignment) then RestoreAssignment(assignment, source) end
    elseif displaced then
        if not AssignmentMatches(source, displaced) then RestoreAssignment(displaced, source) end
    elseif AssignmentMatches(source, assignment) then
        CallSecureProtected("ClearSlot", source, CATEGORY)
    end
end

function drag:Attach(bar, slots, onStart, canDrag)
    local preview = WINDOW_MANAGER:CreateControl(nil, GuiRoot, CT_TEXTURE)
    preview:SetDimensions(36, 36)
    preview:SetDrawTier(DT_HIGH)
    preview:SetDrawLayer(DL_OVERLAY)
    preview:SetMouseEnabled(false)
    preview:SetHidden(true)
    local function PositionPreview()
        local left, top, right, bottom = GuiRoot:GetScreenRect()
        if right <= left or bottom <= top then return end
        local x, y = GetUIMousePosition()
        x = (x - left) * GuiRoot:GetWidth() / (right - left)
        y = (y - top) * GuiRoot:GetHeight() / (bottom - top)
        preview:ClearAnchors()
        preview:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x + 12, y + 12)
    end

    local source, assignment
    local function CancelDrag()
        source, assignment = nil, nil
        preview:SetHandler("OnUpdate", nil)
        preview:SetHidden(true)
    end
    local destinations = {}
    for _, slot in ipairs(slots) do
        destinations[slot.frame] = slot
        slot.frame:SetHandler("OnDragStart", function(_, button)
            if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
            slot.quickslotClick = false
            if not canDrag() or GetCursorContentType() ~= MOUSE_CONTENT_EMPTY or ZO_ActionBar_AreActionBarsLocked()
                or IsActionSlotRestricted(slot.wheelSlot, CATEGORY) then return end
            local initial = ReadAssignment(slot.wheelSlot)
            if not initial then return end
            source, assignment = slot.wheelSlot, initial
            onStart()
            preview:SetTexture(GetSlotTexture(source, CATEGORY))
            PositionPreview()
            preview:SetHandler("OnUpdate", PositionPreview)
            preview:SetHidden(false)
        end)
    end

    EVENT_MANAGER:RegisterForEvent("GeurtsWoodlandQuickslotDrag", EVENT_GLOBAL_MOUSE_UP, function(_, button)
        if button ~= MOUSE_BUTTON_INDEX_LEFT or not source then return end
        local origin, initial = source, assignment
        CancelDrag()
        local control = WINDOW_MANAGER:GetMouseOverControl()
        while control and not destinations[control] do control = control:GetParent() end
        if canDrag() and control and not control:IsControlHidden() then
            MoveAssignment(origin, destinations[control].wheelSlot, initial)
        end
    end)
    bar:SetHandler("OnEffectivelyHidden", CancelDrag)
    HUD_UI_SCENE:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_HIDING then CancelDrag() end
    end)
end

function picker:CanEdit()
    return not self.settings.lockQuickslotAssignments
end

function picker:FitToScreen()
    local preferred = (tonumber(self.settings.quickslotPickerScale) or 100) / 100
    local fit = math.min((GuiRoot:GetWidth() - 24) / self.width, (GuiRoot:GetHeight() - 24) / self.height)
    if fit > 0 then self.control:SetScale(math.min(zo_clamp(preferred, 0.75, 1.25), fit)) end
end

function picker:ApplySettings()
    if not self:CanEdit() then self:Close() end
    if not self.settings.rememberQuickslotSearch then self.lastSearch = nil end
    self:FitToScreen()
end

function picker:RememberSearch()
    if self.slot and self.settings.rememberQuickslotSearch then self.lastSearch = self.search:GetText() end
end

function picker:CancelInventoryRefresh()
    if not self.inventoryRefresh then return end
    zo_removeCallLater(self.inventoryRefresh)
    self.inventoryRefresh = nil
end

function picker:Close()
    if not self.slot then return end
    self:RememberSearch()
    self.slot = nil
    self:CancelInventoryRefresh()
    for _, row in ipairs(self.rows) do row.pressedOption = nil end
    self.search:LoseFocus()
    self.control:SetHidden(true)
end

function picker:ShowPage(page)
    local pageCount = math.max(1, math.ceil(#self.matches / ROWS_PER_PAGE))
    self.page = zo_clamp(page, 1, pageCount)
    for index, row in ipairs(self.rows) do
        local option = self.matches[(self.page - 1) * ROWS_PER_PAGE + index]
        row.option = option
        row.button:SetHidden(not option)
        if option then
            row.icon:SetTexture(option.icon)
            row.name:SetText(option.name)
            row.kind:SetText(option.kind .. (option.count and ("  ×" .. option.count) or ""))
        end
    end
    self.empty:SetHidden(#self.matches > 0)
    self.pages:SetText(string.format("%d / %d", self.page, pageCount))
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pageCount)
end

function picker:Filter(page, keepStatus)
    if not self.slot or not self.activeFilter then return end
    local query = zo_strlower(self.search:GetText())
    local actionType, itemType = self.activeFilter.actionType, self.activeFilter.itemType
    self.matches = {}
    for _, option in ipairs(self.options) do
        if (not actionType or actionType == option.actionType) and (not itemType or itemType == option.itemType)
            and option.search:find(query, 1, true) then
            self.matches[#self.matches + 1] = option
        end
    end
    trace.Sample("search", "active", query ~= "", "matches", #self.matches)
    if not keepStatus then self.status:SetText("") end
    self:ShowPage(page or 1)
end

function picker:SelectFilter(filter)
    trace.Event("filter", filter.label)
    self.activeFilter = filter
    self.settings.lastQuickslotFilter = filter.id
    for _, tab in ipairs(self.filterTabs) do
        tab.indicator:SetHidden(tab.filter ~= filter)
    end
    self:Filter()
end

function picker:Open(slot, action)
    if not slot or slot < 1 or not self:CanEdit() then return end
    self:RememberSearch()
    self:CancelInventoryRefresh()
    for _, row in ipairs(self.rows) do row.pressedOption = nil end
    self.slot, self.action = slot, action
    self.options = ReadOptions(slot, self.settings.quickslotPickerSort)
    trace.Event("picker-open", slot, "options", #self.options)
    self.title:SetText("QuickSlot " .. slot)
    self:UpdateClearButton()
    self:UpdateBinding()
    self.search:SetText(self.settings.rememberQuickslotSearch and (self.lastSearch or "") or "", true)
    local choice = self.settings.quickslotPickerCategory
    local filterId = choice == "last" and self.settings.lastQuickslotFilter or choice
    self:SelectFilter(filtersById[filterId] or filters[1])
    self.control:SetHidden(false)
    if self.settings.focusQuickslotSearch then self.search:TakeFocus() end
end

function picker:GetTileBinding(action)
    local full, key, mod1, mod2, mod3, mod4 =
        ZO_Keybindings_GetHighestPriorityBindingStringFromAction(action, KEYBIND_TEXT_OPTIONS_FULL_NAME)
    if not full or full == "" then return end
    local modifiers = {}
    for _, modifier in ipairs({ mod1, mod2, mod3, mod4 }) do
        if modifier ~= KEY_INVALID then modifiers[#modifiers + 1] = modifierLabels[modifier] or GetKeyName(modifier) end
    end
    if #modifiers == 0 then return full, full end
    return table.concat(modifiers) .. "-" .. GetKeyName(key), full
end

function picker:UpdateBinding()
    if not self.slot then return end
    local key = ZO_Keybindings_GetHighestPriorityBindingStringFromAction(self.action, KEYBIND_TEXT_OPTIONS_FULL_NAME)
    self.bindLabel:SetText(key and key ~= "" and "Hotkey: " .. key or "Set Hotkey")
end

function picker:UpdateClearButton()
    if self.slot then self.clear:SetHidden(not IsSlotUsed(self.slot, CATEGORY)) end
end

function picker:QueueInventoryRefresh()
    if not self.slot or self.inventoryRefresh then return end
    local refresh
    refresh = zo_callLater(function()
        if self.inventoryRefresh ~= refresh then return end
        self.options = ReadOptions(self.slot, self.settings.quickslotPickerSort, self.options)
        self.inventoryRefresh = nil
        self:UpdateClearButton()
        self:Filter(self.page, true)
    end, 100)
    self.inventoryRefresh = refresh
end

function picker:RegisterRefreshEvents()
    local function QueueRefresh() self:QueueInventoryRefresh() end
    EVENT_MANAGER:RegisterForEvent(PICKER_NAME, EVENT_INVENTORY_FULL_UPDATE, QueueRefresh)
    hud.RegisterInventoryEvent(PICKER_NAME, BAG_BACKPACK, QueueRefresh)
    hud.RegisterInventoryEvent(PICKER_NAME, BAG_VENGEANCE, function()
        if IsCurrentCampaignVengeanceRuleset() then QueueRefresh() end
    end)
    SHARED_INVENTORY:RegisterCallback("FullQuestUpdate", QueueRefresh)
    SHARED_INVENTORY:RegisterCallback("SingleQuestUpdate", QueueRefresh)
    EVENT_MANAGER:RegisterForEvent(PICKER_NAME, EVENT_HOTBAR_SLOT_UPDATED, function(_, slot, category)
        if category == CATEGORY and slot == self.slot then self:UpdateClearButton() end
    end)
    EVENT_MANAGER:RegisterForEvent(PICKER_NAME, EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, function() self:UpdateClearButton() end)
end

function picker:Bind()
    local layer, category, action = GetActionIndicesFromName(self.action)
    if not layer then return end
    trace.Event("bind-hotkey", self.slot)
    self:Close()
    ZO_Dialogs_ShowDialog("BINDINGS", {
        layerIndex = layer, categoryIndex = category, actionIndex = action, bindingIndex = 1,
        localizedActionName = GetString(_G["SI_BINDING_NAME_" .. self.action]),
    })
end

function picker:ClearSlot()
    if not self.slot or not self:CanEdit() then return end
    trace.Event("clear-slot", self.slot)
    if CallSecureProtected("ClearSlot", self.slot, CATEGORY) then
        self:Close()
    else
        self.status:SetText("ESO couldn't clear this quickslot.")
    end
end

function picker:Choose(option)
    if not self.slot or not option or not self:CanEdit() then return end
    local assigned = AssignOption(option, self.slot)
    trace.Event(assigned and "assignment-succeeded" or "assignment-rejected", self.slot)
    if assigned and not self.settings.keepQuickslotPickerOpen then
        self:Close()
        return
    end

    self.options = ReadOptions(self.slot, self.settings.quickslotPickerSort)
    self.clear:SetHidden(not IsSlotUsed(self.slot, CATEGORY))
    self:Filter(self.page)
    if assigned then
        self.status:SetText("Assigned " .. option.name .. ".")
    else
        self.status:SetText("ESO couldn't assign that option. Try another one.")
    end
end

function picker:Initialize(parent, ui, settings)
    self.settings = settings
    local width, rowHeight, rowStep, listTop = 620, 36, 39, 122
    local contentWidth = width - 28
    local listHeight = (ROWS_PER_PAGE - 1) * rowStep + rowHeight
    local statusTop = listTop + listHeight + 4
    local footerTop = statusTop + 24
    local height = footerTop + 40
    local colors = ui.colors
    local panel = ui.Control(parent, CT_CONTROL, width, height, 0, 0)
    panel:ClearAnchors()
    panel:SetAnchor(CENTER, GuiRoot, CENTER)
    panel:SetDrawTier(DT_HIGH)
    panel:SetMouseEnabled(true)
    panel:SetHidden(true)
    self.control, self.width, self.height = panel, width, height
    EVENT_MANAGER:RegisterForEvent(PICKER_NAME, EVENT_SCREEN_RESIZED, function() self:FitToScreen() end)
    self:FitToScreen()
    local background = ui.Backdrop(panel, width, height, 0, 0, colors.panel, colors.border)
    ui.RoundPanel(background)

    self.title = ui.Label(panel, 198, 35, 14, 8, 23, colors.gold, nil, true)
    local function Button(text, buttonWidth, x, y, callback)
        local button, label = ui.Button(panel, buttonWidth, 30, x, y, callback, { rounded = true })
        ui.SetLabelSize(label, 14)
        label:SetText(text)
        return button, label
    end
    self.clear = Button("Clear Slot", 106, 222, 11, function() self:ClearSlot() end)
    local _, bindLabel = Button("Set Hotkey", 190, 337, 11, function() self:Bind() end)
    self.bindLabel = bindLabel
    Button("Close", 70, width - 84, 11, function() self:Close() end)

    local searchControl = WINDOW_MANAGER:CreateControlFromVirtual("GeurtsQuickslotSearch", panel, "ZO_DefaultEdit")
    searchControl:SetDimensions(contentWidth - 12, 33)
    searchControl:SetAnchor(TOPLEFT, panel, TOPLEFT, 20, 47)
    searchControl:SetFont("ZoFontEdit20NoShadow")
    searchControl:SetDefaultText("Search quickslot options")
    searchControl:SetHandler("OnTextChanged", function() self:Filter() end)
    searchControl:SetHandler("OnEscape", function() self:Close() end)
    self.search = searchControl
    ui.Backdrop(panel, contentWidth, 35, 14, 46, colors.panel, colors.border)

    self.filterTabs = {}
    local tabX = 14
    for index, filter in ipairs(filters) do
        local button = Button(filter.label, filter.width, tabX, 87, function() self:SelectFilter(filter) end)
        local indicator = ui.Backdrop(button, filter.width - 10, 3, 5, 26, colors.gold, colors.gold)
        indicator:SetHidden(true)
        self.filterTabs[index] = { filter = filter, indicator = indicator }
        tabX = tabX + filter.width + 5
    end

    self.rows = {}
    local function Scroll(_, delta) self:ShowPage(self.page - delta) end
    panel:SetHandler("OnMouseWheel", Scroll)
    for index = 1, ROWS_PER_PAGE do
        local row = {}
        row.button = ui.Button(panel, contentWidth, rowHeight, 14, listTop + (index - 1) * rowStep,
            function()
                local option = row.pressedOption or row.option
                row.pressedOption = nil
                self:Choose(option)
            end, { rounded = true })
        row.button:SetHandler("OnMouseDown", function(_, button)
            if button == MOUSE_BUTTON_INDEX_LEFT then row.pressedOption = row.option end
        end)
        row.button:SetHandler("OnMouseWheel", Scroll)
        row.icon = ui.Control(row.button, CT_TEXTURE, 30, 30, 5, 3)
        row.icon:SetDrawLayer(DL_CONTROLS)
        row.name = ui.Label(row.button, contentWidth - 198, rowHeight, 42, 0, 18, colors.text)
        row.kind = ui.Label(row.button, 140, rowHeight, contentWidth - 146, 0, 14, colors.text, TEXT_ALIGN_RIGHT)
        self.rows[index] = row
    end
    self.empty = ui.Label(panel, contentWidth, 36, 14, listTop + (listHeight - 36) / 2, 17, colors.text, TEXT_ALIGN_CENTER)
    self.empty:SetText("No matching quickslot options")
    self.status = ui.Label(panel, contentWidth, 22, 14, statusTop, 15, colors.gold)
    self.previous = Button("Previous", 98, 14, footerTop, function() self:ShowPage(self.page - 1) end)
    self.next = Button("Next", 98, width - 112, footerTop, function() self:ShowPage(self.page + 1) end)
    self.pages = ui.Label(panel, 130, 30, (width - 130) / 2, footerTop, 15, colors.text, TEXT_ALIGN_CENTER)
    self:RegisterRefreshEvents()
end

hud.quickslotPicker = picker
hud.quickslotDrag = drag
